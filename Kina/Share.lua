-- Kina





















local ADDON, C = ...
local PREFIX = "KinaShare"
local PROTO = 2
local MAX_LEN = 250
local MAX_AUTHORS = 100
local MAX_NOTABLE = 300
local BUILD_JUMP = 400
local MARKET_MAX_AGE = 3 * 86400
local REPLY_COOLDOWN = 60
local HELLO_EVERY = 300

local S = {}
C.Share = S


local DIG = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  n = math.floor(tonumber(n) or 0)
  if n <= 0 then return "0" end
  local s = ""
  while n > 0 do
    local r = n % 36
    s = DIG:sub(r + 1, r + 1) .. s
    n = (n - r) / 36
  end
  return s
end
local function n36(s, max)
  local v = s and tonumber(s, 36)
  if not v or v < 0 or v ~= v then return nil end
  if max and v > max then return nil end
  return v
end
S._b36, S._n36 = b36, n36

local function clean(s) return (tostring(s or ""):gsub("[|;:,]", " "):sub(1, 40)) end

local function db()
  local d = C.db.share
  if type(d) ~= "table" then d = {}; C.db.share = d end
  d.opts = d.opts or {}
  if d.opts.enabled == nil then d.opts.enabled = true end



  if d.opts.guild == nil then d.opts.guild = true end
  if not d.opts.guildOptOut then
    if d.opts.guild == false then d.opts.guild = true; d.opts.guildNote = true end
    d.opts.guildOptOut = true
  end
  if not d.uid then

    d.uid = string.format("%06x%06x", math.random(0, 0xffffff), math.random(0, 0xffffff))
  end
  d.authors = d.authors or {}
  d.lootVer = d.lootVer or 0
  d.lootStamp = d.lootStamp or {}
  d.lootSig = d.lootSig or {}
  return d
end
S.DB = db

local function myName()
  local n, r = UnitName and UnitName("player"), C.Realm()
  return (n or "?") .. "-" .. ((r or "?"):gsub("%s", ""))
end

local function short(name) return (Ambiguate and name and Ambiguate(name, "short")) or name end

local function isMe(from)
  if not from then return true end
  local me = UnitName and UnitName("player")
  return from == me or from == myName() or short(from) == me
    or (C.FirstName and me and not (C.GroupMemberName and C.GroupMemberName(from)) and C.FirstName(from) == C.FirstName(me) and not from:find("-"))
end

local function groupChannel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end



local queue = {}
local THROTTLED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddonMessageThrottle
local tokens, tick = 6, 0
S.dumping = {}
local function enqueue(msg, channel, target, urgent)
  if #msg > 255 then return end


  for _, q in ipairs(queue) do if q.msg == msg and q.channel == channel and q.target == target then return end end
  local it = { msg = msg, channel = channel, target = target, urgent = urgent }


  if urgent then
    local pos = 1
    while queue[pos] and queue[pos].urgent do pos = pos + 1 end
    table.insert(queue, pos, it)
  else queue[#queue + 1] = it end
  if S.sender then S.sender:Show() end
end
S._queue = queue






local LANE_MIN = "2.0.5"
S.LANES = {}
for i = 1, 7 do S.LANES[#S.LANES + 1] = PREFIX .. i end
local isLane = {}
for _, p in ipairs(S.LANES) do isLane[p] = true end
S.IsLane = isLane
local bulk = {}
S._bulk = bulk
local laneTokens = {}
for i = 1, #S.LANES do laneTokens[i] = 8 end
local function vnum(v)
  local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)")
  return a and (tonumber(a) * 1e6 + tonumber(b) * 1e3 + tonumber(c)) or 0
end

function S.LanesOK(channel, target, minVer)
  local F = C.FarmSync
  if not (F and F.KinaVersionOf) then return false end
  local need = vnum(minVer or LANE_MIN)
  if channel == "WHISPER" then return vnum(F.KinaVersionOf(target) or "") >= need end
  if channel ~= "PARTY" and channel ~= "RAID" then return false end
  local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
  local unitBase = (channel == "RAID") and "raid" or "party"
  local any = false
  for i = 1, (channel == "RAID") and n or math.max(0, n - 1) do
    local nm = UnitName and UnitName(unitBase .. i)
    if nm and not (UnitIsUnit and UnitIsUnit(unitBase .. i, "player")) then
      local v = F.KinaVersionOf(nm)
      if v then
        if vnum(v) < need then return false end
        any = true
      end
    end
  end
  return any
end
local function enqueueBulk(msg, channel, target)
  if #msg > 255 then return end
  bulk[#bulk + 1] = { msg = msg, channel = channel, target = target }
  if S.sender then S.sender:Show() end
end
S._enqueueBulk = enqueueBulk


local peakQ = 0
function S.Progress()
  local now = GetTime and GetTime() or 0
  local best
  for _, b in pairs(S._incoming or {}) do
    if b.what == "M" and now - (b.last or b.time or 0) < 60 then
      local n = 0; for _ in pairs(b.rows or {}) do n = n + 1 end
      local exp = (b.expect and b.expect > 0) and b.expect or nil


      if exp and n >= exp then exp = false end
      local took = now - (b.time or now)
      local eta = (exp and n > 0 and took > 2) and math.max(1, math.floor((exp - n) * took / n + 0.5)) or nil
      if exp ~= false then best = { dir = "in", who = b.from, pct = exp and math.min(99, math.floor(n * 100 / exp)) or nil, n = n, total = exp, eta = eta } end
    end
  end
  if best then return best end
  local q = #queue + #bulk
  if q == 0 then peakQ = 0; S.sendT0 = nil; return nil end
  if S.dumping and S.dumping.M then
    if q > peakQ then peakQ = q end


    S.sendT0 = S.sendT0 or now
    local took, done = now - S.sendT0, peakQ - q
    local eta = (took >= 4 and done >= 8) and math.max(1, math.floor(q * took / done + 0.5)) or nil
    return { dir = "out", pct = peakQ > 0 and math.floor(done * 100 / peakQ) or 0, eta = eta }
  end
end

local sender = CreateFrame("Frame")
S.sender = sender
sender:Hide()
local laneTick = 0
local function sendLanes(dt)
  if #bulk == 0 then return end
  laneTick = laneTick + dt
  if laneTick >= 1 then
    laneTick = 0
    for i = 1, #laneTokens do laneTokens[i] = math.min(8, laneTokens[i] + 1) end
  end
  if InCombatLockdown and InCombatLockdown() and IsInInstance and IsInInstance() then return end
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  for i, lp in ipairs(S.LANES) do
    if #bulk == 0 then break end
    if laneTokens[i] >= 1 then
      local it = table.remove(bulk, 1)
      laneTokens[i] = laneTokens[i] - 1
      local ok, result = pcall(C_ChatInfo.SendAddonMessage, lp, it.msg, it.channel, it.target)
      if ok and THROTTLED and result == THROTTLED then table.insert(bulk, 1, it); laneTokens[i] = 0
        if S.sendStat then S.sendStat.throttled = (S.sendStat.throttled or 0) + 1 end
      else
        S.sent = (S.sent or 0) + 1
        if ok and C.NetLog then pcall(C.NetLog, "out", it.channel, it.target, it.msg) end
      end
    end
  end
  if #bulk == 0 and S.laneEnd then

    local e = S.laneEnd; S.laneEnd = nil

    local st = S.sendStat
    if st and C.db then
      st.secs = math.floor(((GetTime and GetTime() or 0) - (st.t0 or 0)) * 10 + 0.5) / 10
      st.t, st.t0 = C.Now(), nil
      C.db.sendLog = type(C.db.sendLog) == "table" and C.db.sendLog or {}
      table.insert(C.db.sendLog, 1, st)
      while #C.db.sendLog > 10 do table.remove(C.db.sendLog) end
      S.sendStat = nil
    end
    enqueue(e.msg, e.channel, e.target, true)
  end
end
C.GuardScript(sender, "OnUpdate", "Share:145", function(self, dt)
  tick = tick + dt
  if tick >= 1 then tick = 0; tokens = math.min(6, tokens + 1) end
  pcall(sendLanes, dt)
  if #queue == 0 and #bulk == 0 then self:Hide(); return end
  if #queue == 0 then return end
  if tokens < 1 then return end
  if InCombatLockdown and InCombatLockdown() then


    local inst = IsInInstance and IsInInstance()
    local k = queue[1].msg:sub(1, 1)
    if inst or not (k == "H" or k == "K" or k == "Z" or k == "W" or k == "X" or k == "U" or k == "G" or k == "R" or k == "S" or k == "T") then return end
  end
  local it = table.remove(queue, 1)
  tokens = tokens - 1
  local k, what = it.msg:match("^(%u)|%x+|(%u)")
  if k == "E" and what then S.dumping[what] = nil end
  S.sent = (S.sent or 0) + 1
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end

  if it.channel == "WHISPER" and not (C.CanWhisper and C.CanWhisper(it.target)) then S.dropped = (S.dropped or 0) + 1; return end
  C.lastSend = { k = it.msg:sub(1, 1) .. (it.msg:match("^S|[^|]*|[^|]*|(%u)") or ""), t = GetTime and GetTime() or 0 }
  local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, it.msg, it.channel, it.target)
  if ok and THROTTLED and result == THROTTLED then table.insert(queue, 1, it); tokens = 0
  elseif ok and C.NetLog then pcall(C.NetLog, "out", it.channel, it.target, it.msg) end
end)


local function packed(head, parts, sep, channel, target)
  local msg = head
  local fresh = true
  for _, p in ipairs(parts) do
    if #msg + #p + 1 > MAX_LEN and not fresh then
      enqueue(msg, channel, target); msg = head; fresh = true
    end
    msg = msg .. (fresh and "" or sep) .. p
    fresh = false
  end
  if not fresh then enqueue(msg, channel, target) end
end




local function lootSig(r)
  local n = (r.kills or 0) + (r.looted or 0) * 7 + (r.pp or 0) * 13 + (r.skins or 0) * 17
    + math.floor(r.coin or 0) + math.floor(r.ppCoin or 0)
  for _, t in ipairs({ r.items, r.ppItems, r.skinItems }) do
    if t then for _, q in pairs(t) do n = n + q end end
  end
  return n
end

function S.StampLoot()
  local d = db()
  local bumped = false
  for npc, r in pairs(C.db.loot) do
    if type(r) == "table" then
      local sig = lootSig(r)
      if d.lootSig[npc] ~= sig then
        if not bumped then d.lootVer = d.lootVer + 1; bumped = true end
        d.lootSig[npc] = sig; d.lootStamp[npc] = d.lootVer
      end
    end
  end
  return d.lootVer
end

local function offerTime()
  local t = 0
  for _, o in pairs(C.db.offers or {}) do if type(o) == "table" and (o.t or 0) > t then t = o.t end end
  return t
end

local function vendorTime()
  local t = 0
  for _, v in pairs(C.db.vendor) do if type(v) == "table" and (v.t or 0) > t then t = v.t end end
  return t
end


local lastHello = {}
local function hello(channel, target, force)
  local d = db()
  if not d.opts.enabled then return false end
  local key = channel .. (target or "")
  local now = GetTime and GetTime() or 0
  if not force and lastHello[key] and now - lastHello[key] < 30 then return false end
  lastHello[key] = now

  local profs = {}
  for p, sk in pairs(C.char.prof or {}) do
    local n = tostring(p):gsub("[^%a ]", "")
    if n ~= "" and #profs < 8 then profs[#profs + 1] = n .. "=" .. b36(sk) end
  end
  local cls = (UnitClass and select(2, UnitClass("player"))) or "?"

  local share = not C.ShareData or C.ShareData()
  local rep = C.Rep and C.Rep.Announce and C.Rep.Announce() or 0
  local msg = table.concat({ "H", d.uid, b36(PROTO), clean(myName()), clean(C.MarketKey()),
    b36(share and C.market.scanTime or 0), b36(share and S.StampLoot() or 0), b36(share and vendorTime() or 0), b36(share and offerTime() or 0),
    (cls:gsub("%A", "")), b36((UnitLevel and UnitLevel("player")) or 0), table.concat(profs, ","), b36(S.CommStamp()),

    rep >= 0 and b36(rep) or "x", (tostring((C.Update and C.Update.Announced and C.Update.Announced()) or C.version or ""):gsub("[^%d%.]", "")), tostring(S.MyStanding and S.MyStanding() or ""), S.MyFlags and S.MyFlags() or "", tostring(C.BUILD or 0),
    b36(C.Mentor and C.Mentor.Count() or 0),

    b36(S.MyXP and S.MyXP() or 0) .. "x",


    (function()
      local P = C.Progress
      local ok, st = pcall(function() return P and P.State() end)
      if not (ok and st) then return "" end
      return b36(math.floor(st.xp or 0)) .. "." .. b36(math.floor(st.renown or 0)) .. "." .. b36(math.floor(st.gold or 0)) .. "s"
    end)(),

    (function()
      local P = C.Progress
      local ok, st = pcall(function() return P and P.State() end)
      if not (ok and st and st.best) then return "" end
      return b36(math.floor(((C.Progress and C.Progress.BestGph and C.Progress.BestGph()) or 0) * 100)) .. "b"
    end)(),

    (function()
      local Bd = C.Board
      if not (Bd and Bd.DisplayName) then return "" end
      local n, p = Bd.DisplayName()
      return p and (n .. "." .. p .. "q") or ""
    end)() }, "|")



  do
    local ring = ""
    if C.db and C.db.ring and C.Skin and C.Skin.Earned and C.Skin.Earned(C.db.ring) then ring = C.db.ring end
    local pets = 0
    if C.Pets and C.Pets.Count then local ok, n = pcall(C.Pets.Count); if ok and n then pets = n end end
    local cos = ring .. "." .. b36(pets) .. "c"
    local parts = {}
    for piece in (msg .. "|"):gmatch("([^|]*)|") do parts[#parts + 1] = piece end
    while #parts < 22 do parts[#parts + 1] = "" end
    local withCos = table.concat(parts, "|") .. "|" .. cos

    if #withCos > 250 and parts[12] and parts[12] ~= "" then
      parts[12] = ""; withCos = table.concat(parts, "|") .. "|" .. cos
    end
    if #withCos <= 250 then
      msg = withCos

      local lk = C.db and C.db.look
      if type(lk) == "table" and (lk.banner or lk.hoard or lk.star or lk.bond) then
        local function d(v) v = tonumber(v) or 0; return b36(math.max(0, math.min(35, math.floor(v)))) end
        local s = d(lk.banner) .. d(lk.hoard) .. d(lk.star) .. d(lk.bond) .. "k"
        if #s == 5 and #msg + 1 + #s <= 250 then msg = msg .. "|" .. s end
      end
    end
  end


  if #msg > 250 and (msg:find("%.[12]q$") or msg:find("%.[12]q|[%a]*%.%w+c$")) then
    local parts = {}
    for piece in (msg .. "|"):gmatch("([^|]*)|") do parts[#parts + 1] = piece end
    if parts[12] then parts[12] = "" end
    msg = table.concat(parts, "|")
  end
  if #msg > 250 then

    local parts = {}
    for piece in (msg .. "|"):gmatch("([^|]*)|") do parts[#parts + 1] = piece end
    if parts[12] and parts[12] ~= "" then parts[12] = ""; msg = table.concat(parts, "|") end
  end
  if #msg > 250 then msg = msg:sub(1, 250):gsub("|[^|]*$", "") end
  enqueue(msg, channel, target, true)
  return true
end
S._hello = hello



function S.SendDigest(channel)
  local d = db()
  if not (d.opts.enabled and (not C.ShareData or C.ShareData())) then return end
  local parts = {}
  for uid, a in pairs(d.authors or {}) do
    if a.loot and (a.loot.ver or 0) > 0 and uid:match("^%x+$") then parts[#parts + 1] = uid .. "." .. b36(a.loot.ver) end
  end
  parts[#parts + 1] = d.uid .. "." .. b36(S.StampLoot())

  if #parts > 0 then packed(table.concat({ "T", d.uid, "", "dgs", "0", "" }, "|"), parts, ",", channel, nil) end
end

function S.Announce(force)
  local used = {}
  if not db().opts.enabled then return used end
  local g = groupChannel()
  if g and hello(g, nil, force) then used[#used + 1] = g:lower() end
  if db().opts.guild and IsInGuild and IsInGuild() and hello("GUILD", nil, force) then used[#used + 1] = "guild" end
  if db().opts.guild and IsInGuild and IsInGuild() and force then pcall(S.SendDigest, "GUILD") end
  if g and force then pcall(S.SendDigest, g) end
  return used
end


local lastReply = {}
local ladderOut

ladderOut = function(L)
  if not L or not L[1] then return "" end
  local out = {}
  for i = 1, math.min(8, #L) do
    local st = L[i]
    out[i] = b36(math.ceil(st[1])) .. "." .. b36(st[2] or 1) .. "." .. b36(st[3] or 1)
  end
  return table.concat(out, ",")
end
local function ladderIn(s)
  if not s or s == "" then return nil end
  local L = {}
  for p, q, c in s:gmatch("(%w+)%.(%w+)%.(%w+)") do
    p = n36(p, 1e11)
    if p and p > 0 and #L < 8 then L[#L + 1] = { p, n36(q, 1e7) or 1, n36(c, 1e6) or 1 } end
  end
  return L[1] and L or nil
end
S.LadderIn = ladderIn







local COMPACT_MIN = "2.0.19"
local function ladderOutN(L, base)
  if not L or not L[1] then return "" end
  local out, last = {}, math.floor(base or 0)
  for i = 1, math.min(8, #L) do
    local st = L[i]
    local p = math.ceil(st[1])
    if p < last then last = 0 end
    local q, c = st[2] or 1, st[3] or 1
    out[i] = b36(p - last) .. "." .. b36(q) .. (c ~= q and ("." .. b36(c)) or "")
    last = p
  end
  return table.concat(out, ",")
end
local function ladderInN(s, base)
  if not s or s == "" then return nil end
  local L, last = {}, math.floor(base or 0)
  for lv in s:gmatch("[^,]+") do
    local p, q, c = lv:match("^(%w+)%.(%w+)%.?(%w*)$")
    p = p and n36(p, 1e11)
    if p and #L < 8 then
      q = n36(q, 1e7) or 1
      last = last + p
      if last > 0 then L[#L + 1] = { last, q, (c ~= "" and n36(c, 1e6)) or q } end
    end
  end
  return L[1] and L or nil
end
S.LadderOutN, S.LadderInN = ladderOutN, ladderInN
local function sendMarket(ch, to, uid)
  local m = C.market
  local parts = {}
  local compact = S.LanesOK(ch, to, COMPACT_MIN)
  local zeroS = function(v) v = math.floor(tonumber(v) or 0); return v > 0 and b36(v) or "" end
  for id, mi in pairs(m.items or {}) do
    if (mi.m or mi.sl) and not mi.t then



      local r = C.Item(id)
      local n = 0

      if r and C.IsGear(r) and (r.q or 0) >= 2 then n = 3
      elseif r and r.cls == 7 then n = 3
      else
        local v = C.VendorPrice and C.VendorPrice(id, true) or 0
        for _, st in ipairs(mi.l or {}) do if v and v > 0 and st[1] < v then n = n + 1 end end
      end
      local L = n > 0 and mi.l or nil
      local trimmed = L and {} or nil
      if L then for i = 1, math.min(n, #L) do trimmed[i] = L[i] end end
      if compact then
        local d = mi.d or mi.m or 0
        local q, nn = math.floor(mi.q or 0), math.floor(mi.n or 0)
        parts[#parts + 1] = table.concat({ b36(id), zeroS(mi.m), (d ~= (mi.m or 0)) and zeroS(d) or "", zeroS(q),
          (nn == q) and "" or b36(nn), ladderOutN(trimmed, mi.m) }, ":")
      else
        parts[#parts + 1] = table.concat({ b36(id), b36(mi.m or 0), b36(mi.d or mi.m or 0), b36(mi.q or 0), b36(mi.n or 0),
          ladderOut(trimmed), "" }, ":")
      end
    end
  end
  local ver = m.scanTime or 0
  S.dumping.M = true
  local begin = table.concat({ "B", uid, "M", b36(ver), b36(#parts) }, "|")
  local finish = table.concat({ "E", uid, "M", b36(ver), b36(#parts) }, "|")
  if S.LanesOK(ch, to) then


    local ok = C_ChatInfo and pcall(C_ChatInfo.SendAddonMessage, PREFIX, begin, ch, to)
    if not ok then enqueue(begin, ch, to, true) end

    local head = "M|" .. uid .. "|" .. (compact and "~" or "")
    local msg, fresh = head, true
    S.sendStat = { t0 = GetTime and GetTime() or 0, parts = #parts, bytes = 0, msgs = 0, compact = compact, to = to or ch }
    for _, p in ipairs(parts) do
      if #msg + #p + 1 > MAX_LEN and not fresh then
        enqueueBulk(msg, ch, to); S.sendStat.bytes = S.sendStat.bytes + #msg; S.sendStat.msgs = S.sendStat.msgs + 1
        msg = head; fresh = true
      end
      msg = msg .. (fresh and "" or ";") .. p; fresh = false
    end
    if not fresh then enqueueBulk(msg, ch, to); S.sendStat.bytes = S.sendStat.bytes + #msg; S.sendStat.msgs = S.sendStat.msgs + 1 end
    S.laneEnd = { msg = finish, channel = ch, target = to }
    return
  end

  enqueue(begin, ch, to, true)
  packed("M|" .. uid .. "|", parts, ";", ch, to)
  enqueue(finish, ch, to)
end

local function itemParts(t)
  local parts = {}
  for id, n in pairs(t or {}) do
    n = math.floor(n + 0.5)
    if n > 0 then parts[#parts + 1] = b36(id) .. ":" .. b36(n) end
  end
  return parts
end

local function sendLoot(ch, to, uid, base)
  local d = db()



  local relay = uid ~= d.uid
  local a = relay and d.authors and d.authors[uid]
  if relay and not (a and a.loot and a.loot.npcs) then return end
  local ver = relay and (a.loot.ver or 0) or S.StampLoot()
  local src = relay and a.loot.npcs or C.db.loot
  local count = 0
  enqueue(table.concat({ "B", uid, "L", b36(ver), b36(base) }, "|"), ch, to)
  for npc, r in pairs(src) do
    local stamp = relay and (r.v or ver) or (d.lootStamp[npc] or 0)
    if type(r) == "table" and stamp > base and ((r.kills or 0) + (r.looted or 0) + (r.pp or 0)) > 0 then
      count = count + 1
      local nums = table.concat({ b36(r.kills), b36(r.looted), b36(r.coin), b36(r.coinLoots), b36(r.pp),
        b36(r.ppCoin), b36(r.skins), b36(r.lvl), r.elite and "1" or "0", r.rare and "1" or "0" }, ":")
      enqueue(table.concat({ "L", uid, b36(npc), nums, clean(r.nm) }, "|"), ch, to)
      for k, t in pairs({ c = r.items, p = r.ppItems, s = r.skinItems }) do
        local parts = itemParts(t)
        if #parts > 0 then packed(table.concat({ "I", uid, b36(npc), k, "" }, "|"), parts, ";", ch, to) end
      end
      if r.locs then
        local parts = {}
        for map, p in pairs(r.locs) do
          parts[#parts + 1] = table.concat({ b36(map), b36(p.x * 1000), b36(p.y * 1000), b36(p.n) }, ":")
        end
        if #parts > 0 then packed(table.concat({ "P", uid, b36(npc), "" }, "|"), parts, ";", ch, to) end
      end
    end
  end
  enqueue(table.concat({ "E", uid, "L", b36(ver), b36(count) }, "|"), ch, to)
end

local function sendOffers(ch, to, uid, base)
  local parts, ver = {}, 0
  for id, o in pairs(C.db.offers or {}) do
    if type(o) == "table" and o.each and (o.t or 0) > base and not (o.who or ""):find("Kina Scout") then
      parts[#parts + 1] = table.concat({ b36(id), b36(o.each * 100), b36(o.t or 0), clean(o.who):sub(1, 20), clean(o.where):sub(1, 20) }, ":")
      if (o.t or 0) > ver then ver = o.t end
    end
  end
  enqueue(table.concat({ "B", uid, "O", b36(ver), b36(base) }, "|"), ch, to)
  packed("O|" .. uid .. "|", parts, ";", ch, to)
  enqueue(table.concat({ "E", uid, "O", b36(ver), b36(#parts) }, "|"), ch, to)
end

local function sendVendor(ch, to, uid, base)
  local parts = {}
  local ver = 0
  for id, v in pairs(C.db.vendor) do
    if type(v) == "table" and v.p and (v.t or 0) > base then
      parts[#parts + 1] = table.concat({ b36(id), b36(v.p), b36(v.t or 0) }, ":")
      if (v.t or 0) > ver then ver = v.t end
    end
  end
  enqueue(table.concat({ "B", uid, "V", b36(ver), b36(base) }, "|"), ch, to)
  packed("V|" .. uid .. "|", parts, ";", ch, to)
  enqueue(table.concat({ "E", uid, "V", b36(ver), b36(#parts) }, "|"), ch, to)
end



local function inMyGroup(name)
  return C.InGroupName and C.InGroupName(name) or false
end
S.guildHeard = {}




local function notable()
  local d = db()
  if type(d.notable) ~= "table" then d.notable = {} end
  return d.notable
end
function S.Remember(name, a)
  local k = tostring(name or ""):lower():match("^[^%-%s]+")
  if not k or k == "" then return end
  local lv = a.rep and tonumber(a.rep.lv)
  local stand, scar = tonumber(a.stand), a.flags and a.flags:find("b") and true or nil
  local list = notable()
  local e = list[k]
  if not e then
    if not ((lv and lv >= 2) or (stand and stand < 0) or scar) then return end
    local n = 0; for _ in pairs(list) do n = n + 1 end
    if n >= MAX_NOTABLE then
      local old, ot
      for kk, x in pairs(list) do if not ot or (x.t or 0) < ot then old, ot = kk, x.t or 0 end end
      if old then list[old] = nil end
    end
    e = {}; list[k] = e
  end
  if lv and lv > 0 then
    if (e.lv or 0) - lv >= 1 and not e.reset then e.reset = { lv = e.lv, worst = e.worst, t = C.Now() } end
    e.lv = math.max(e.lv or 0, lv)
  end
  if stand and stand < (e.worst or 0) then e.worst = stand end
  if scar then e.scar = true end
  e.t = C.Now()
end
function S.Notable(name)
  local k = tostring(name or ""):lower():match("^[^%-%s]+")
  return k and notable()[k] or nil
end


function S.MyFlags()
  local ok, m = pcall(function() return C.Rep and C.Rep.Mine and C.Rep.Mine() end)
  return (C.Mentor and C.Mentor.NewFlag and C.Mentor.NewFlag() or "")
    .. ((C.TrackOnly and C.TrackOnly()) and "t" or "")



    .. ((C.BETA or (C.Unlocked and C.Unlocked() and C.PUBLIC)) and "d" or "")
end
local standCache, standAt = nil, 0
function S.MyXP()
  if not (C.Rep and C.Rep.Mine and C.ShareData and C.ShareData()) then return 0 end
  local ok, m = pcall(C.Rep.Mine)
  return ok and m and m.ok ~= false and math.floor(m.xp or 0) or 0
end
function S.MyStanding()
  if GetTime and GetTime() - standAt < 60 and standCache then return standCache end
  local ok, m = pcall(function() return C.Rep and C.Rep.Mine and C.Rep.Mine() end)
  standCache, standAt = (ok and m and m.rep) or 0, GetTime and GetTime() or 0
  return standCache
end

local function authorFor(name)
  local d = db()
  local want = tostring(name or ""):lower():match("^[^%-%s]+")
  if not want then return nil end
  local best
  for _, a in pairs(d.authors or {}) do
    local hit = (a.name and tostring(a.name):lower():match("^[^%-%s]+") == want)
      or (a.char and a.char.from and tostring(a.char.from):lower():match("^[^%-%s]+") == want)
      or (type(a.chars) == "table" and a.chars[want] ~= nil)
    if hit and (not best or (a.seen or 0) > (best.seen or 0)) then best = a end
  end
  return best, want
end
S.AuthorFor = authorFor


function S.UIDOf(name)
  local d = db()
  local want = tostring(name or ""):lower():match("^[^%-%s]+")
  if not want then return nil end
  if C.IsMyChar and C.IsMyChar(want) then return d.uid end
  local best, bu
  for u, a in pairs(d.authors or {}) do
    local hit = (a.name and tostring(a.name):lower():match("^[^%-%s]+") == want)
      or (a.char and a.char.from and tostring(a.char.from):lower():match("^[^%-%s]+") == want)
      or (type(a.chars) == "table" and a.chars[want] ~= nil)
    if hit and (not best or (a.seen or 0) > (best.seen or 0)) then best, bu = a, u end
  end
  return bu
end

function S.NameOf(uid)
  local a = uid and db().authors and db().authors[uid]
  if not a then return nil end
  return (a.char and a.char.from) or a.name
end
function S.CharsOf(uid)
  local a = uid and db().authors and db().authors[uid]
  local out = {}
  for k in pairs(type(a and a.chars) == "table" and a.chars or {}) do out[#out + 1] = k:sub(1, 1):upper() .. k:sub(2) end
  table.sort(out)
  return out
end
function S.StandingOf(name)
  local a = authorFor(name)
  return a and a.stand or nil
end


function S.ProfileOf(name)
  local best, want = authorFor(name)
  if not best then return nil end

  local ch = (type(best.chars) == "table" and best.chars[want]) or best.char
  local nt = S.Notable(name)
  return { stand = best.stand, kinaLv = best.rep and best.rep.lv, seen = best.seen, char = ch, ver = best.ver, build = best.build,
    scar = ((best.flags and best.flags:find("b")) or (nt and nt.scar)) and true or nil, reset = nt and nt.reset or nil,
    recruits = best.recruits, xp = best.xp, dev = best.dev, season = best.season, ring = best.ring, pets = best.pets, look = best.look }
end
function S.CharOf(name)
  local best, want = authorFor(name)
  if not best then return nil end
  return (type(best.chars) == "table" and best.chars[want]) or best.char
end

function S.GroupHasProf(prof)
  local d = db()
  for _, a in pairs(d.authors or {}) do
    local ch = a.char
    if ch and ch.profs and ch.profs[prof] and ch.from and inMyGroup(ch.from) and C.Now() - (ch.t or 0) < 1800 then return ch.from end
  end
end

local function onQuery(from, rest)
  local uid, what, base = rest:match("^(%x+)|(%u)|(%w+)$")
  local d = db()
  if not uid then return end
  if uid ~= d.uid and not (what == "L" and d.authors and d.authors[uid] and d.authors[uid].loot) then return end
  base = n36(base) or 0
  local channel, target = "WHISPER", from
  local g = groupChannel()
  if g and inMyGroup(from) then channel, target = g, nil end
  if S.dumping[what] then return end
  if what ~= "C" and C.ShareData and not C.ShareData() then return end
  local key = (target or channel) .. uid .. what .. base
  local now = GetTime and GetTime() or 0
  if lastReply[key] and now - lastReply[key] < REPLY_COOLDOWN then return end


  local who = from .. uid .. what
  if lastReply[who] and now - lastReply[who] < REPLY_COOLDOWN then return end
  lastReply[key], lastReply[who] = now, now
  if what == "M" then sendMarket(channel, target, uid)
  elseif what == "L" then sendLoot(channel, target, uid, base)
  elseif what == "V" then sendVendor(channel, target, uid, base)
  elseif what == "C" then S.SendComm(channel, target, uid)
  elseif what == "O" then sendOffers(channel, target, uid, base) end
end


local requested = {}
local function authorOf(uid, create)
  local d = db()
  local a = d.authors[uid]
  if a or not create then return a end
  local n = 0; for _ in pairs(d.authors) do n = n + 1 end
  if n >= MAX_AUTHORS then

    local oldest, ot
    for u, x in pairs(d.authors) do if not ot or (x.seen or 0) < ot then oldest, ot = u, x.seen or 0 end end
    if oldest then d.authors[oldest] = nil end
  end
  a = {}; d.authors[uid] = a
  return a
end

local incoming
local function ask(from, uid, what, base)
  local key = uid .. what
  local b = incoming and incoming[from .. uid .. what]
  if b and (GetTime and GetTime() or 0) - (b.last or b.time or 0) < 90 then return end
  local now = GetTime and GetTime() or 0
  if requested[key] and now - requested[key] < 120 then return end
  requested[key] = now
  enqueue(table.concat({ "Q", uid, what, b36(base) }, "|"), "WHISPER", from)
end
local function onDigest(from, me, list, channel)
  local d = db()
  if not me or me == d.uid or not (channel ~= "WHISPER" or inMyGroup(from) or S.guildHeard[from]) then return end
  if C.ShareData and not C.ShareData() then return end
  local asked = 0
  for uid, v in list:gmatch("(%x+)%.(%w+)") do
    v = n36(v) or 0
    local have = (uid ~= d.uid) and ((d.authors and d.authors[uid] and d.authors[uid].loot and d.authors[uid].loot.ver) or 0) or math.huge

    if uid ~= me and v > have and asked < 3 then ask(from, uid, "L", have); asked = asked + 1 end
  end
end
S._onDigest = onDigest

local function onHello(from, rest, channel)
  local f = {}
  for v in (rest .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
  local uid, proto, name, mkey, scanT, lootV, vendT, offT = f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8]
  local d = db()
  if not (uid and uid:match("^%x+$") and scanT and lootV and vendT) or uid == d.uid or n36(proto) ~= PROTO then return end
  local a = authorOf(uid, true)
  a.name, a.seen = name, C.Now()
  if channel == "GUILD" then S.guildHeard[from] = true; pcall(S.CourierDeliver, from) end
  if S.syncHeard then S.syncHeard[from] = true end
  if f[15] and f[15]:match("^%-?%d+$") then a.stand = tonumber(f[15]) end
  if f[14] and f[14]:match("^%d+%.%d+%.%d+$") then a.ver = f[14] end


  a.build = tonumber(f[17]) or a.build


  local b = tonumber(f[17])


  local isDev = type(f[16]) == "string" and f[16]:find("d", 1, true) ~= nil
  a.dev = isDev or nil
  if b and not isDev and inMyGroup(from) and b <= (C.BUILD or 0) + BUILD_JUMP and b > (S.newestBuild or C.BUILD or 0) then
    S.newestBuild = b; S.newestVer = a.ver
    if C.db then C.db.newestSeen = { b = b, v = a.ver } end
  end

  local wasT = type(a.flags) == "string" and a.flags:find("t", 1, true) ~= nil
  a.flags = f[16] or a.flags
  local isT = type(a.flags) == "string" and a.flags:find("t", 1, true) ~= nil
  if inMyGroup(from) then
    local nm = C.Books and C.Books.Name and C.Books.Name(from) or from
    S.trackSaid = S.trackSaid or {}
    if isT and not S.trackSaid[uid] then
      S.trackSaid[uid] = true
      C.Print(string.format("|cffffc54a%s's Kina is set to tracker only:|r they're not part of your group farms.", tostring(nm)))
    elseif not isT and wasT then
      S.trackSaid[uid] = nil
      C.Print(string.format("|cff33ff66%s's Kina is back in group farms|r.", tostring(nm)))
    end
  end

  if f[18] then a.recruits = n36(f[18], 9999) or a.recruits end
  local xs = f[19] and f[19]:match("^(%w-)x$")
  if xs then a.xp = n36(xs, 99999999) or a.xp end
  local sx, sr, sg = (f[20] or ""):match("^(%w+)%.(%w+)%.(%w+)s$")
  if sx then a.season = { xp = n36(sx, 1e9) or 0, renown = n36(sr, 1e9) or 0, gold = n36(sg, 1e9) or 0, t = C.Now() } end
  local sb = (f[21] or ""):match("^(%w+)b$")
  if sb and a.season then a.season.gph = (n36(sb, 1e9) or 0) / 100 end


  local boardName, boardP = (f[22] or ""):match("^(%a+)%.([12])q$")

  local cr, cp = (f[23] or ""):match("^(%a*)%.(%w+)c$")
  if cp then
    a.ring = (cr == "rose" or cr == "obsession") and cr or nil
    a.pets = n36(cp, 999)
  end

  do
    local lb, lh, ls, ld = (f[24] or ""):match("^(%w)(%w)(%w)(%w)k$")
    if lb then
      local function pickN(c, max) local n = n36(c, max); return (n and n >= 1) and n or nil end
      a.look = { banner = pickN(lb, 8), hoard = pickN(lh, 10), star = pickN(ls, 5), bond = pickN(ld, 4) }
    elseif cp then a.look = nil end
  end
  if a.season and C.Board and C.Board.Note then
    pcall(C.Board.Note, { n = boardName or from, p = tonumber(boardP), r = a.season.renown or 0, g = math.floor((a.season.gph or 0) * 10000),
      f = math.floor((a.season.gold or 0) * 100), t = C.Now(), v = a.ver, pt = a.pets,

      ng = a.season.gph == nil and 1 or nil }, nil)
  end
  if S.onHello then pcall(S.onHello, from, uid, a, channel) end


  if f[14] and f[14]:match("^%d+%.%d+%.%d+$") and not isDev and inMyGroup(from) and (tonumber(f[17]) or 0) > (C.BUILD or 0) and (tonumber(f[17]) or 0) <= (C.BUILD or 0) + BUILD_JUMP then
    S.newerSeen = S.newerSeen or {}
    if not S.newerSeen[f[14]] then
      S.newerSeen[f[14]] = true
      C.Print(string.format("|cffffc54a%s is on Kina %s, you're on %s: update Kina|r (download the new zip, replace the Kina folder, /reload).", C.Books and C.Books.Name and C.Books.Name(from) or from, f[14], tostring(C.version)))
    end
  end
  if C.FarmSync and C.FarmSync.Upgrade and inMyGroup(from) then pcall(C.FarmSync.Upgrade) end

  if f[9] and f[9]:match("^%u+$") then
    local profs = {}
    for pn, sk in (f[11] or ""):gmatch("([%a ]+)=(%w+)") do profs[pn] = n36(sk, 1000) end
    a.char = { class = f[9], level = n36(f[10], 100), profs = profs, from = from, t = C.Now() }



    local ck = tostring(from):lower():match("^[^%-%s]+")
    if ck then
      a.chars = type(a.chars) == "table" and a.chars or {}
      a.chars[ck] = a.char
      local n, old, ot = 0
      for k, c in pairs(a.chars) do n = n + 1; if not ot or (c.t or 0) < ot then old, ot = k, c.t or 0 end end
      if n > 12 and old then a.chars[old] = nil end
    end
    if C.OnKinaMate then pcall(C.OnKinaMate, name or from, a.char) end

    if C.Board and C.Board.Link then
      local gu
      if channel == "GUILD" and C.Board.MyGuild then gu = C.Board.MyGuild()
      else local ok, g = pcall(function() return GetGuildInfo and GetGuildInfo(from) end); if ok and g then gu = g end end
      pcall(C.Board.Link, from, uid, gu, f[9], n36(f[10], 100), true)
    end
  end

  if f[13] == "x" then a.rep = { lv = -1, t = C.Now() }
  elseif f[13] and f[13] ~= "" then a.rep = { lv = math.min(n36(f[13]) or 0, (C.Rep and C.Rep.MAX_LEVEL) or 50), t = C.Now() } end
  pcall(S.Remember, a.char and a.char.from or name or from, a)


  if not (channel ~= "WHISPER" or inMyGroup(from) or S.guildHeard[from]) then return end
  if C.ShareData and not C.ShareData() then
    if channel ~= "WHISPER" and channel ~= "GUILD" then hello(channel, nil, false) end
    return
  end
  scanT, lootV, vendT = n36(scanT) or 0, n36(lootV) or 0, n36(vendT) or 0
  if mkey == clean(C.MarketKey()) and scanT > ((a.market and a.market.t) or 0)
     and C.Now() - scanT < MARKET_MAX_AGE then
    ask(from, uid, "M", 0)
  end
  if lootV > ((a.loot and a.loot.ver) or 0) then ask(from, uid, "L", (a.loot and a.loot.ver) or 0) end
  if vendT > ((a.vend and a.vend.t) or 0) then ask(from, uid, "V", (a.vend and a.vend.t) or 0) end
  offT = n36(offT) or 0
  if offT > ((a.off and a.off.t) or 0) then ask(from, uid, "O", (a.off and a.off.t) or 0) end
  local commV = n36(f[12]) or 0
  if commV > 0 and commV ~= ((a.comm and a.comm.v) or 0) and inMyGroup(from) then ask(from, uid, "C", 0) end

  if channel ~= "WHISPER" and channel ~= "GUILD" then hello(channel, nil, false)
  elseif channel == "GUILD" then hello("WHISPER", from, false) end
end
S._onHello = onHello


incoming = {}
S._incoming = incoming
local function buf(from, uid, what)
  local b = incoming[from .. uid .. what]
  if b then b.last = GetTime and GetTime() or 0 end
  return b
end

local function onBegin(from, rest)
  local uid, what, ver, base = rest:match("^(%x+)|(%u)|(%w+)|(%w+)$")
  if what and what ~= "C" and C.ShareData and not C.ShareData() then return end
  if not uid or uid == db().uid then return end
  local old = incoming[from .. uid .. what]
  if old and old.ver == (n36(ver) or 0) and (GetTime and GetTime() or 0) - (old.last or old.time or 0) < 90 then return end
  incoming[from .. uid .. what] = { what = what, ver = n36(ver) or 0, base = n36(base) or 0, expect = (what == "M") and n36(base) or nil,
    rows = {}, npcs = {}, time = GetTime and GetTime() or 0, from = from }
end

local onMarketN
local function onMarket(from, rest)
  if rest:match("^%x+|~") then return onMarketN(from, (rest:gsub("|~", "|", 1))) end
  local uid, list = rest:match("^(%x+)|(.*)$")
  local b = uid and buf(from, uid, "M")
  if not b then return end
  b.last = GetTime and GetTime() or 0
  for part in list:gmatch("[^;]+") do
    local id, m, dd, q, n, L, SL = part:match("^(%w+):(%w+):(%w+):(%w+):(%w+):?([%w%.,]*):?([%w%.,]*)$")
    id, m = n36(id, 10000000), n36(m, 1e11)
    if id and m then
      local row = { m = (m > 0) and m or nil, d = n36(dd, 1e11) or m, q = n36(q, 1e7) or 0, n = n36(n, 1e6) or 0,
        l = ladderIn(L) or {}, sl = ladderIn(SL) }
      if row.m or row.sl then b.rows[id] = row end
    end
  end
end


onMarketN = function(from, rest)
  local uid, list = rest:match("^(%x+)|(.*)$")
  local b = uid and buf(from, uid, "M")
  if not b then return end
  b.last = GetTime and GetTime() or 0
  for part in list:gmatch("[^;]+") do
    local id, m, dd, q, n, L = part:match("^(%w+):(%w*):(%w*):(%w*):(%w*):?([%w%.,]*)$")
    id, m = n36(id, 10000000), (m and m ~= "") and n36(m, 1e11) or 0
    if id and m then
      local sl = nil
      local qq = (q ~= "" and n36(q, 1e7)) or 0
      local row = { m = (m > 0) and m or nil, d = (dd ~= "" and n36(dd, 1e11)) or m, q = qq,
        n = (n ~= "" and n36(n, 1e6)) or qq, l = ladderInN(L, m) or {}, sl = sl }
      if row.m then b.rows[id] = row end
    end
  end
end

S._sendMarket, S._onMarketN, S._onMarket = sendMarket, onMarketN, onMarket
local function npcBuf(b, npc)
  local e = b.npcs[npc]
  if not e then e = { items = {}, ppItems = {}, skinItems = {} }; b.npcs[npc] = e end
  return e
end

local function onLoot(from, rest)
  local uid, npc, nums, name = rest:match("^(%x+)|(%w+)|([%w:]+)|(.*)$")
  local b = uid and buf(from, uid, "L")
  npc = n36(npc, 10000000)
  if not (b and npc) then return end
  local f = {}
  for v in nums:gmatch("[^:]+") do f[#f + 1] = v end
  local e = npcBuf(b, npc)
  e.kills, e.looted, e.coin, e.coinLoots = n36(f[1], 1e7) or 0, n36(f[2], 1e7) or 0, n36(f[3], 1e12) or 0, n36(f[4], 1e7) or 0
  e.pp, e.ppCoin, e.skins = n36(f[5], 1e7) or 0, n36(f[6], 1e12) or 0, n36(f[7], 1e7) or 0
  local lvl = n36(f[8], 100); if lvl and lvl > 0 then e.lvl = lvl end
  e.elite = f[9] == "1"; e.rare = (f[10] == "1") or nil
  if name and name ~= "" then e.nm = name end
end

local function onItems(from, rest)
  local uid, npc, k, list = rest:match("^(%x+)|(%w+)|(%l)|(.*)$")
  local b = uid and buf(from, uid, "L")
  npc = n36(npc, 10000000)
  if not (b and npc) then return end
  local e = npcBuf(b, npc)
  local t = (k == "p" and e.ppItems) or (k == "s" and e.skinItems) or e.items
  for id, n in list:gmatch("(%w+):(%w+)") do
    id, n = n36(id, 10000000), n36(n, 1e7)
    if id and n and n > 0 then t[id] = n end
  end
end

local function onPlaces(from, rest)
  local uid, npc, list = rest:match("^(%x+)|(%w+)|(.*)$")
  local b = uid and buf(from, uid, "L")
  npc = n36(npc, 10000000)
  if not (b and npc) then return end
  local e = npcBuf(b, npc)
  e.locs = e.locs or {}
  for map, x, y, n in list:gmatch("(%w+):(%w+):(%w+):(%w+)") do
    map, x, y, n = n36(map, 100000), n36(x, 1000), n36(y, 1000), n36(n, 1000)
    if map and x and y then e.locs[map] = { x = x / 1000, y = y / 1000, n = math.max(1, n or 1) } end
  end
end

local function onVendor(from, rest)
  local uid, list = rest:match("^(%x+)|(.*)$")
  local b = uid and buf(from, uid, "V")
  if not b then return end
  for id, p, t in list:gmatch("(%w+):(%w+):(%w+)") do
    id, p, t = n36(id, 10000000), n36(p, 1e10), n36(t, 4e9)
    if id and p and p > 0 then b.rows[id] = { p = p, t = t or 0 } end
  end
end

local function onOffers(from, rest)
  local uid, list = rest:match("^(%x+)|(.*)$")
  local b = uid and buf(from, uid, "O")
  if not b then return end
  for id, each, t, who, where in list:gmatch("(%w+):(%w+):(%w+):([^:;]*):([^:;]*)") do
    id, each, t = n36(id, 10000000), n36(each, 1e12), n36(t, 4e9)
    if id and each and each > 0 then b.rows[id] = { each = each / 100, t = t or 0, who = who, where = where } end
  end
end
S._onOffers = onOffers

local received = {}
S.received = received

local function onEnd(from, rest)
  local uid, what, ver = rest:match("^(%x+)|(%u)|(%w+)|(%w+)$")
  local key = uid and (from .. uid .. what)
  local b = key and incoming[key]
  if not b then return end

  if what == "M" and b.expect and b.expect > 0 and C.After then
    local n = 0; for _ in pairs(b.rows) do n = n + 1 end
    local now = GetTime and GetTime() or 0
    b.endAt = b.endAt or now
    if n < b.expect and now - (b.last or now) < 10 and now - b.endAt < 60 then
      C.After(1, function() if incoming[key] == b then onEnd(from, rest) end end)
      return
    end
  end
  incoming[key] = nil; requested[uid .. what] = nil
  ver = n36(ver) or 0
  local a = authorOf(uid, true)
  a.seen = C.Now()
  local count = 0
  if what == "M" then
    for _ in pairs(b.rows) do count = count + 1 end
    if count > 0 and ver > ((a.market and a.market.t) or 0) then
      a.market = { mkey = C.MarketKey(), t = ver, items = b.rows }
      S.InvalidateMarket()
      C.Print(string.format("share: got a group member's scan (%d prices). Kina uses the newest scan in your group.", count))
    end
  elseif what == "L" then
    a.loot = a.loot or { ver = 0, npcs = {} }
    if b.base > 0 and (a.loot.ver or 0) < b.base then return end
    if b.base == 0 then a.loot.npcs = {} end
    for npc, e in pairs(b.npcs) do e.v = ver; a.loot.npcs[npc] = e; count = count + 1 end
    a.loot.ver = ver
  elseif what == "V" then

    for id, v in pairs(b.rows) do
      local mine = C.db.vendor[id]
      if not mine or (mine.t or 0) < v.t then
        local r = C.Item(id)
        C.db.vendor[id] = { p = v.p, t = v.t, c = r and r.vend, from = a.name }
        count = count + 1
      end
    end
    a.vend = { t = math.max(ver, (a.vend and a.vend.t) or 0) }
  elseif what == "C" then
    for _ in pairs(b.rows) do count = count + 1 end
    if count > 0 then a.comm = { v = ver, t = C.Now(), npcs = b.rows } end
  elseif what == "O" then

    C.db.offers = C.db.offers or {}
    for id, o in pairs(b.rows) do
      local mine = C.db.offers[id]
      if not mine or o.each < mine.each or ((mine.t or 0) < o.t and mine.who == o.who) then
        C.db.offers[id] = { each = o.each, pack = 1, cost = o.each, stock = "unlimited", where = o.where,
          who = (o.who ~= "" and o.who or "?") .. " (via " .. short(a.name or from) .. ")", t = o.t }
        count = count + 1
      end
    end
    a.off = { t = math.max(ver, (a.off and a.off.t) or 0) }
  end
  local rec = received[uid] or { name = a.name }
  received[uid] = rec
  rec[what] = (rec[what] or 0) + count
  if count > 0 and C.NetNote then
    local lbl = (what == "M" and "an AH scan") or (what == "L" and "mob loot records") or (what == "O" and "merchant prices") or (what == "C" and "community mob records") or "vendor prices"
    pcall(C.NetNote, string.format("got %s from %s: %d %s (group/guild)", lbl, (C.Board and C.Board.NetName and (C.Board.NetName(short(a.name or from)) or "a hidden player")) or short(a.name or from), count, what == "M" and "items" or "records"))
  end
  if count > 0 and db().opts.verbose then
    local label = (what == "M" and "AH prices") or (what == "L" and "mob loot records") or (what == "O" and "merchant prices") or (what == "C" and "community mob records") or "vendor prices"
    C.Print(string.format("share: %d %s from %s.", count, label, short(a.name or from)))
  end
  if count > 0 and C.Refresh then pcall(C.Refresh) end
end




local snapshots
function S.InvalidateMarket() snapshots = nil end
local function buildSnapshots()
  local list = {}
  if C.market.items and C.market.scanTime then
    list[#list + 1] = { t = C.market.scanTime, items = C.market.items, own = true }
  end
  local mk, now = C.MarketKey(), C.Now()
  local d = db()
  for _, a in pairs(d.opts.enabled and d.authors or {}) do
    local m = a.market
    if m and m.mkey == mk and m.items and now - (m.t or 0) < MARKET_MAX_AGE then
      list[#list + 1] = { t = m.t, items = m.items, name = a.name }
    end
  end

  if C.NetPrices and C.NetPrices.Snapshot then
    local ok, cs = pcall(C.NetPrices.Snapshot)
    if ok and cs then list[#list + 1] = cs end
  end
  table.sort(list, function(x, y) return x.t > y.t end)
  list.ownT = C.market.scanTime
  snapshots = list
  return list
end


function S.NewestScan()
  local t, who = C.market.scanTime or 0, nil
  local mk, d = C.MarketKey(), db()
  for _, a in pairs(d.opts.enabled and d.authors or {}) do
    local m = a.market
    if m and m.mkey == mk and (m.t or 0) > t then t, who = m.t, a.name end
  end
  return t, who
end

function S.MarketItem(id)
  if snapshots and snapshots.ownT ~= C.market.scanTime then snapshots = nil end
  local own = C.market.items and C.market.items[id]
  local om = own and own.m


  local best, bestName, bestT
  for _, s in ipairs(snapshots or buildSnapshots()) do
    local mi = s.items[id]


    if mi and not s.own and om and om > 0 and mi.m and (mi.m > om * 3 or mi.m < om / 3) then


      local mine = C.market.scanTime or 0
      if not ((mi.t or s.t or 0) > mine + 300 and (mi.net or 0) >= 2) then mi = nil end
    end
    if mi then
      local t = mi.t or s.t or 0
      if not bestT or t > bestT then best, bestName, bestT = mi, s.name, t end
    end
  end
  return best, bestName, bestT
end


C.MarketItem = S.MarketItem




local function addInto(dst, src)
  for id, n in pairs(src or {}) do dst[id] = (dst[id] or 0) + n end
end

function S.LootRecord(npc)
  local own = C.db.loot[npc]
  local d = C.db.share
  local others
  if d and d.opts and d.opts.enabled ~= false and d.authors then
    for _, a in pairs(d.authors) do
      local e = a.loot and a.loot.npcs and a.loot.npcs[npc]
      if e then others = others or {}; others[#others + 1] = e end
    end
  end
  if not others then return own end
  local r = { kills = 0, looted = 0, coin = 0, coinLoots = 0, pp = 0, ppCoin = 0, skins = 0,
    items = {}, ppItems = {}, skinItems = {}, sharedKills = 0, sharedAuthors = #others }
  if own then
    for k, v in pairs(own) do if type(v) ~= "table" then r[k] = v end end
    addInto(r.items, own.items); addInto(r.ppItems, own.ppItems); addInto(r.skinItems, own.skinItems)
    if own.locs then r.locs = {}; for map, p in pairs(own.locs) do r.locs[map] = { x = p.x, y = p.y, n = p.n } end end
  end
  for _, e in ipairs(others) do
    local k = math.max(e.looted or 0, e.pp or 0)
    r.kills = r.kills + k; r.sharedKills = r.sharedKills + k
    r.looted = r.looted + (e.looted or 0)
    r.coin = r.coin + (e.coin or 0); r.coinLoots = r.coinLoots + (e.coinLoots or 0)
    r.pp = r.pp + (e.pp or 0); r.ppCoin = r.ppCoin + (e.ppCoin or 0); r.skins = r.skins + (e.skins or 0)
    addInto(r.items, e.items); addInto(r.ppItems, e.ppItems); addInto(r.skinItems, e.skinItems)
    r.nm = r.nm or e.nm; r.lvl = r.lvl or e.lvl
    if r.elite == nil then r.elite = e.elite end
    r.rare = r.rare or e.rare
    for map, p in pairs(e.locs or {}) do
      r.locs = r.locs or {}
      local q = r.locs[map]
      if not q then r.locs[map] = { x = p.x, y = p.y, n = p.n }
      else
        local n = q.n + p.n
        q.x = (q.x * q.n + p.x * p.n) / n; q.y = (q.y * q.n + p.y * p.n) / n; q.n = n
      end
    end
  end
  return r
end

C.LootRecord = S.LootRecord


function S.LootNPCs()
  local set = {}
  for npc in pairs(C.db.loot) do set[npc] = true end
  local d = C.db.share
  if d and d.opts and d.opts.enabled ~= false and d.authors then
    for _, a in pairs(d.authors) do
      for npc in pairs(a.loot and a.loot.npcs or {}) do set[npc] = true end
    end
  end
  return set
end
C.LootNPCs = S.LootNPCs








local COURIER_KINDS = { dsp = true, plea = true, ext = true }
local function cdb() local d = db(); d.courier = d.courier or {}; return d.courier end
S._cdb = cdb

function S.Courier(p)
  do return false end
  if not (IsInGuild and IsInGuild()) or not COURIER_KINDS[p.kind or ""] then return false end
  local msg = table.concat({ "T", db().uid, p.who or "", "crh", tostring(math.floor(p.amt or 0)), clean(myName()) .. "#" .. p.kind .. "#" .. ((tostring(p.ref or "")):gsub("[|#]", "")) }, "|")
  enqueue(msg, "GUILD", nil, false)
  p.couriered = C.Now()
  return true
end

function S.OnCourier(from, uid, to, action, amt, label, channel)
  if channel ~= "GUILD" then return end
  local orig, kind, ref = tostring(label or ""):match("^([^#]*)#(%a+)#(.*)$")
  local mode = action == "crd" and "d" or "h"
  if not orig or not uid or uid == db().uid or not COURIER_KINDS[kind] then return end
  local mine = C.FirstName and C.FirstName(UnitName and UnitName("player"))
  local forMe = C.FirstName and ((C.FirstName(to) == mine) or (C.IsMyChar and C.IsMyChar(to)))
  if forMe then
    if kind == "dsp" and C.OnDispute then C.OnDispute(orig, tonumber(amt), ref)
    elseif C.OnDebtNote then C.OnDebtNote(kind, orig, tonumber(amt), ref) end
    return
  end
  if mode ~= "h" then return end
  local c = cdb()
  local key = orig .. "|" .. to .. "|" .. kind .. "|" .. ref
  c[key] = { uid = uid, orig = orig, to = to, kind = kind, amt = tonumber(amt) or 0, ref = ref, t = C.Now() }

  local n, oldest, ot = 0
  for k, q in pairs(c) do
    if C.Now() - (q.t or 0) > 14 * 86400 then c[k] = nil
    else n = n + 1; if not ot or q.t < ot then oldest, ot = k, q.t end end
  end
  if n > 60 and oldest then c[oldest] = nil end
end

function S.CourierDeliver(name)
  do local c = db().courier; if c and next(c) then db().courier = {} end; return end
  local who = C.FirstName and C.FirstName(name)
  if not who then return end
  for k, q in pairs(cdb()) do
    if C.FirstName(q.to) == who then
      enqueue(table.concat({ "T", q.uid, q.to, "crd", tostring(q.amt), q.orig .. "#" .. q.kind .. "#" .. q.ref }, "|"), "GUILD", nil, true)
      cdb()[k] = nil
    end
  end
end


local frame = CreateFrame("Frame")
local groupSize = 0
frame:SetScript("OnEvent", function(_, event, ...)
  if not C.ready then return end


  if not db().opts.enabled and not (event == "CHAT_MSG_ADDON" and type(select(2, ...)) == "string" and (select(2, ...)):match("^T|")) then return end
  if event == "CHAT_MSG_ADDON" then
    local prefix, text, channel, from = ...
    if (prefix ~= PREFIX and not isLane[prefix]) or type(text) ~= "string" or isMe(from) then return end

    if C.NetLog then pcall(C.NetLog, "in", channel, from, text) end
    if C.LearnName then pcall(C.LearnName, from) end
    if type(from) == "string" and from:find(" ") then from = (C.GroupMemberName and C.GroupMemberName(from)) or from:match("^(%S+)") end
    if C.Heard then C.Heard(from) end
    if channel == "GUILD" and not db().opts.guild and not text:match("^T|") then return end
    local kind, rest = text:match("^(%u)|(.*)$")
    if not kind then return end
    do local u = rest:match("^(%x+)"); local a = u and db().authors and db().authors[u]; if a then a.seen = C.Now() end end
    local ok, err = pcall(function()
      if kind == "H" then onHello(from, rest, channel)
      elseif kind == "Q" then onQuery(from, rest)
      elseif kind == "B" then onBegin(from, rest)
      elseif kind == "M" then onMarket(from, rest)
      elseif kind == "L" then onLoot(from, rest)
      elseif kind == "I" then onItems(from, rest)
      elseif kind == "P" then onPlaces(from, rest)
      elseif kind == "V" then onVendor(from, rest)
      elseif kind == "O" then onOffers(from, rest)
      elseif kind == "E" then onEnd(from, rest)
      elseif kind == "C" then S._onComm(from, rest)
      elseif kind == "T" then
        local uid, to, action, amt, label = rest:match("^(%x+)|([^|]*)|(%a+)|(%d+)|(.*)$")
        if action and S.DEBT_ACTIONS[action] then return end
        local mine = C.FirstName and C.FirstName(UnitName and UnitName("player"))


        local forMe = C.FirstName and ((C.FirstName(to) == mine) or (C.IsMyChar and C.IsMyChar(to)))
        if uid and uid ~= db().uid and action == "req" and C.FirstName and C.FirstName(to) == mine and C.OnSettleRequest then
          C.OnSettleRequest(from, tonumber(amt), label)
        elseif uid and uid ~= db().uid and action == "cnf" and C.FirstName and C.FirstName(to) == mine and C.OnSettleConfirm then
          C.OnSettleConfirm(from, tonumber(amt), label)
        elseif uid and uid ~= db().uid and action == "fgv" and forMe and C.OnForgiven then
          C.OnForgiven(from, tonumber(amt), label)
        elseif uid and uid ~= db().uid and action == "dsp" and forMe and C.OnDispute then
          C.OnDispute(from, tonumber(amt), label)
        elseif uid and uid ~= db().uid and action == "dsn" and forMe and C.OnDisputeDenied then
          C.OnDisputeDenied(from, label)
        elseif uid and uid ~= db().uid and action == "dsa" and forMe and C.OnForgiveAck then
          C.OnForgiveAck(from, label, "dsp")
        elseif uid and uid ~= db().uid and action == "rcv" and forMe and C.OnReceipt then
          C.OnReceipt(from, label)
        elseif uid and uid ~= db().uid and action == "fga" and forMe and C.OnForgiveAck then
          C.OnForgiveAck(from, label)
        elseif uid and uid ~= db().uid and (action == "plea" or action == "ext") and forMe and C.OnDebtNote then
          C.OnDebtNote(action, from, tonumber(amt), label)
        elseif uid and uid ~= db().uid and action == "rqr" and forMe and C.Record then
          C.Record.OnRequest(from)
        elseif uid and uid ~= db().uid and action == "rec" and forMe and C.Record then
          C.Record.OnRecord(from, label)
        elseif uid and uid ~= db().uid and (action == "crh" or action == "crd") then
          S.OnCourier(from, uid, to, action, amt, label, channel)
        elseif uid and uid ~= db().uid and action == "dgs" then
          if db().opts.enabled then onDigest(from, uid, label, channel) end
        elseif uid and uid ~= db().uid and (action == "prh" or action == "prs") and C.PriceHold then
          C.PriceHold.OnMessage(from, action, tonumber(amt), label)
        elseif uid and uid ~= db().uid and action == "clk" and forMe and C.OnDebtClock then
          C.OnDebtClock(from, tonumber(amt), label)
        elseif uid and uid ~= db().uid and action == "vch" and C.FirstName and C.FirstName(to) == mine and C.Vouch then
          C.Vouch.OnVouch(from, tonumber(amt), label)
          if C.Vouch.Ack then C.Vouch.Ack(from, label) end
        elseif uid and uid ~= db().uid and action == "vca" and C.FirstName and C.FirstName(to) == mine and C.Vouch and C.Vouch.OnAck then
          C.Vouch.OnAck(from, label)
        elseif uid and uid ~= db().uid and action == "tmp" and C.InGroupName and C.InGroupName(from) then
          C.Print(string.format("|cffff4030%s's Kina found loot in the %s farm log under their name that they never looted.|r That farm's numbers may be wrong.", tostring(from), tostring(label or "group")))
        elseif uid and uid ~= db().uid and (action == "pla" or action == "exa") and C.FirstName and C.FirstName(to) == mine and C.OnForgiveAck then
          C.OnForgiveAck(from, label, action == "pla" and "plea" or "ext")
        end
      elseif kind == "S" then
        local uid, payload_to, payload = rest:match("^(%x+)|([^|]*)|(.*)$")
        local to = payload_to
        if uid and uid ~= db().uid and C.FarmSync then
          local mine = C.FarmSync.First(UnitName and UnitName("player"))
          if to == "" or to == mine then C.FarmSync.Receive(from, payload) end
        end
      elseif kind == "Z" and C.session and C.session.sync and not rest:match("^%x+|decline|") then

        if not S.warnedOld then S.warnedOld = true; C.Print(tostring(from) .. " runs an older Kina: group farms need Kina 0.15 or newer on both sides.") end
      elseif kind == "Z" then
        local uid, cmd, label, campKey = rest:match("^(%x+)|(%a+)|?([^|]*)|?(.*)$")
        if uid and uid ~= db().uid and ((C.TrackOnly and C.TrackOnly()) or (C.IsTrackerAuthor and C.IsTrackerAuthor(db().authors[uid]))) then

        elseif uid and uid ~= db().uid and C.InGroupName and C.InGroupName(from) then

          if cmd == "start" and not C.session then
            if C.FarmSync and C.FarmSync.AskSolo then C.FarmSync.AskSolo(from, label, campKey) end
          elseif cmd == "decline" then
            if C.FarmSync and C.FarmSync.OnDecline then C.FarmSync.OnDecline(from, label) end
          elseif cmd == "stop" and C.session then C.StopSession(nil, "group stopped", false, true)
          elseif cmd == "pause" then C.PauseSession(true, true)
          elseif cmd == "resume" then C.PauseSession(true, false) end
          C.lastSync = { t = C.Now(), cmd = cmd, from = from, ok = true }
        elseif uid and uid ~= db().uid then
          C.lastSync = { t = C.Now(), cmd = cmd, from = from, ok = false }
          C.Print("ignored a farm " .. tostring(cmd) .. " from " .. tostring(from) .. ": Kina can't find them in your group.")
        end
      elseif kind == "X" then
        local uid, k, id, n, on, who = rest:match("^(%x+)|(%a)|(%w+)|(%w+)|(%d)|?(.*)$")
        if uid and uid ~= db().uid and C.OnFarmEdit and C.InGroupName and C.InGroupName(from) then
          C.OnFarmEdit(k, n36(id), n36(n), who, on == "1", (from:match("^([^%-]+)") or from))
        end
      elseif kind == "W" then
        local uid, secs, net, coin, items, kills, paused = rest:match("^(%x+)|(%w+)|(%w+)|(%w+)|(%w+)|(%w+)|(%d)")
        local used = n36(rest:match("^%x+|%w+|%w+|%w+|%w+|%w+|%d|(%w+)") or "0", 1e11) or 0
        if uid and uid ~= db().uid and C.InGroupName and C.InGroupName(from) then
          C.groupView = { from = (from:match("^([^%-]+)") or from), secs = n36(secs), net = (n36(net, 1e11) or 0) - used, coin = n36(coin, 1e11),
            items = n36(items, 1e11), used = used, kills = n36(kills), paused = paused == "1", t = GetTime and GetTime() or 0 }
          if C.RefreshWidget then C.RefreshWidget() end
        end
      elseif kind == "K" then
        local uid, guid = rest:match("^(%x+)|(.+)$")
        if uid and uid ~= db().uid and C.session and C.countKill and C.InGroupName and C.InGroupName(from)
          and not (C.TrackOnly and C.TrackOnly()) and not (C.IsTrackerAuthor and C.IsTrackerAuthor(db().authors[uid])) then C.countKill(guid, true) end
      elseif kind == "U" then
        local uid, id, n = rest:match("^(%x+)|(%w+)|(%w+)$")
        if uid and uid ~= db().uid and C.OnFarmUse and C.InGroupName and C.InGroupName(from)
          and not (C.TrackOnly and C.TrackOnly()) and not (C.IsTrackerAuthor and C.IsTrackerAuthor(db().authors[uid])) then C.OnFarmUse(from, n36(id), n36(n) or 1) end
      elseif kind == "Y" then
        local uid, list = rest:match("^(%x+)|(.*)$")
        if uid and uid ~= db().uid and C.OnGroupSplit and C.InGroupName and C.InGroupName(from) then
          local by = {}
          for who, sg, v in list:gmatch("([^;=]+)=(%-?)(%w+)") do by[who] = (n36(v, 1e11) or 0) * (sg == "-" and -1 or 1) end
          C.OnGroupSplit(by, (from:match("^([^%-]+)") or from))
        end
      elseif kind == "G" then
        local uid, list = rest:match("^(%x+)|(.*)$")
        if uid and uid ~= db().uid and C.InGroupName and C.InGroupName(from) then
          local by = {}
          for who, sg, v in list:gmatch("([^;=]+)=(%-?)(%w+)") do by[who] = (n36(v, 1e11) or 0) * (sg == "-" and -1 or 1) end
          C.groupLive = { by = by, from = (from:match("^([^%-]+)") or from), t = GetTime and GetTime() or 0 }
        end
      elseif kind == "R" then
        local uid = rest:match("^(%x+)")
        local last = C.db.sessions and C.db.sessions[1]
        if uid and uid ~= db().uid and C.InGroupName and C.InGroupName(from) and last and last.gsplit and last.gsplit.mine
          and last.stop and C.Now() - last.stop < 1800 then S.SendSplit(last.gsplit.by) end
      elseif S.kinds[kind] then
        S.kinds[kind](from, rest, channel)
      elseif kind == "F" then
        local uid, st, sp, inc = rest:match("^(%x+)|(%w+)|(%w+)|(%w+)$")
        if uid and uid ~= db().uid and C.OnPartnerFarm then C.OnPartnerFarm(from, n36(st), n36(sp), n36(inc, 1e11) or 0) end
      end
    end)
    if not ok and (C.debug or kind == "Z" or kind == "F" or kind == "Y" or kind == "G" or kind == "R" or kind == "S" or kind == "U" or kind == "T" or kind == "W" or kind == "X" or kind == "K") then
      C.Print("group farm message (" .. tostring(kind) .. ") from " .. tostring(from) .. " failed: " .. tostring(err) .. ". Please report it on the Feedback page.")
    end
  elseif event == "GROUP_ROSTER_UPDATE" then
    local size = GetNumGroupMembers and GetNumGroupMembers() or 0
    if size > groupSize then C.After(4, function() S.Announce(true) end) end
    groupSize = size
  end
end)





function S.CommStamp()
  do return 0 end
  local pool = C.CommunityPool and C.CommunityPool() or {}
  local k = 0
  for _, p in pairs(pool) do if p.kills >= 20 then k = k + p.kills end end
  return k
end
function S.SendComm(ch, to, uid)
  local pool = C.CommunityPool and C.CommunityPool() or {}
  local parts = {}
  for npc, p in pairs(pool) do
    if p.kills >= 20 then
      local it = {}
      for id, n in pairs(p.items) do it[#it + 1] = b36(id) .. "." .. b36(n) end

      local part = b36(npc) .. ":" .. b36(p.kills) .. ":" .. table.concat(it, ",")
      if #part > 200 then part = part:sub(1, 200):gsub(",[^,]*$", "") end
      parts[#parts + 1] = part
    end
  end
  S.dumping.C = true
  enqueue(table.concat({ "B", uid, "C", b36(S.CommStamp()), "0" }, "|"), ch, to)
  packed("C|" .. uid .. "|", parts, ";", ch, to)
  enqueue(table.concat({ "E", uid, "C", b36(S.CommStamp()), b36(#parts) }, "|"), ch, to)
end
local function onComm(from, rest)
  local uid, list = rest:match("^(%x+)|(.*)$")
  local b = uid and buf(from, uid, "C")
  if not b then return end
  b.last = GetTime and GetTime() or 0
  for part in list:gmatch("[^;]+") do
    local npc, k, items = part:match("^(%w+):(%w+):([%w%.,]*)$")
    npc, k = n36(npc, 1e7), n36(k, 1e7)
    if npc and k and k > 0 then
      local it = {}
      for id, n in (items or ""):gmatch("(%w+)%.(%w+)") do id, n = n36(id, 1e7), n36(n, 1e6); if id and n then it[id] = n end end
      b.rows[npc] = { kills = k, items = it }
    end
  end
end
S._onComm = onComm

function S.CommPools()
  local out = {}
  local d = db()
  for _, a in pairs(d.opts.enabled and d.authors or {}) do
    if a.comm and a.comm.npcs and C.Now() - (a.comm.t or 0) < 3 * 86400 then out[#out + 1] = { name = a.name, npcs = a.comm.npcs } end
  end
  return out
end


function S.SyncStatus()
  local LABEL = { M = "AH prices", L = "mob loot", C = "community drops", V = "vendor prices", O = "merchant prices" }
  local parts = {}
  for _, b in pairs(incoming) do
    if (GetTime and GetTime() or 0) - (b.last or b.time or 0) < 120 then
      local n = 0
      for _ in pairs(b.rows) do n = n + 1 end
      for _ in pairs(b.npcs) do n = n + 1 end
      parts[#parts + 1] = string.format("%s from %s %d%s", LABEL[b.what] or b.what, short(b.from or "?"), n, b.expect and ("/" .. b.expect) or "")
    end
  end
  local out = 0
  for _ in pairs(queue) do out = out + 1 end
  if #queue > 0 then parts[#parts + 1] = string.format("sending %d messages", #queue) end
  return table.concat(parts, ", ")
end



function S.SendKill(guid)
  local ch = groupChannel()
  if not ch or not db().opts.enabled or type(guid) ~= "string" then return end
  enqueue("K|" .. db().uid .. "|" .. guid, ch, nil, true)
end


function S.SendFarmCmd(cmd, label, campKey)
  local ch = groupChannel()
  if not ch or not db().opts.enabled or not (C.GroupSize and C.GroupSize() > 1) then return end
  if C.TrackOnly and C.TrackOnly() then return end
  enqueue(table.concat({ "Z", db().uid, cmd, ((label or ""):gsub("|", "")), campKey or "" }, "|"), ch, nil, true)
end

function S.SendGroupView(v)
  local ch = groupChannel()
  if not ch or not db().opts.enabled then return end

  enqueue(table.concat({ "W", db().uid, b36(v.secs), b36(math.max(0, v.net + (v.used or 0))), b36(math.max(0, v.coin)), b36(math.max(0, v.items)),
    b36(v.kills or 0), v.paused and "1" or "0", b36(math.max(0, v.used or 0)) }, "|"), ch, nil, true)
end

function S.SendLiveSplit(by)
  local ch = groupChannel()
  if not ch or not db().opts.enabled then return end
  local parts = {}
  for who, v in pairs(by) do parts[#parts + 1] = (who:gsub("[|;=]", "")) .. "=" .. (v < 0 and "-" or "") .. b36(math.floor(math.abs(v) + 0.5)) end
  enqueue("G|" .. db().uid .. "|" .. table.concat(parts, ";"), ch, nil, true)
end

function S.AskSplit()
  local ch = groupChannel()
  if ch and db().opts.enabled then enqueue("R|" .. db().uid, ch, nil, true) end
end

function S.SendSync(payload, to)
  local ch = groupChannel()
  if not ch or not db().opts.enabled then return end
  enqueue(table.concat({ "S", db().uid, to or "", payload }, "|"), ch, nil, true)
end



S.DEBT_ACTIONS = { req = true, cnf = true, fgv = true, fga = true, dsp = true, dsn = true, dsa = true, rcv = true,
  plea = true, ext = true, pla = true, exa = true, crh = true, crd = true, clk = true }



function S.SendSyncBulk(payload)
  local ch = groupChannel()
  if not ch or not db().opts.enabled then return end
  local msg = table.concat({ "S", db().uid, "", payload }, "|")
  if #msg > 255 then return end
  if not S.LanesOK(ch, nil) then return enqueue(msg, ch, nil, true) end
  for _, q in ipairs(bulk) do if q.msg == msg then return end end
  local pos = 1
  while bulk[pos] and bulk[pos].sync do pos = pos + 1 end
  table.insert(bulk, pos, { msg = msg, channel = ch, sync = true })
  if S.sender then S.sender:Show() end
end

function S.SendSettle(action, to, amt, label)
  if S.DEBT_ACTIONS[action or ""] then return end
  local ch = groupChannel()
  if not ch or not db().opts.enabled then return end
  enqueue(table.concat({ "T", db().uid, to or "", action, tostring(math.floor(amt or 0)), ((tostring(label or "")):gsub("|", "")) }, "|"), ch, nil, true)
end

function S.SendForgive(to, amt, ref, kind)
  if S.DEBT_ACTIONS[kind or "fgv"] then return end

  local ch = groupChannel()
  local msg = table.concat({ "T", db().uid, to or "", kind or "fgv", tostring(math.floor(amt or 0)), ((tostring(ref or "")):gsub("|", "")) }, "|")
  if ch then enqueue(msg, ch, nil, true)


  elseif db().opts.guild and C.GuildOnline and C.GuildOnline(to) then enqueue(msg, "GUILD", nil, true)
  end
end


function S.SendHold(action, n, label, members)
  if not db().opts.enabled then return end
  local msg = table.concat({ "T", db().uid, "", action, tostring(math.floor(n or 0)), ((tostring(label or "")):gsub("|", "")) }, "|")
  local ch = groupChannel()
  if ch then enqueue(msg, ch, nil, true)
  else for _, who in ipairs(members or {}) do enqueue(msg, "WHISPER", who) end end
end




C.UPDATE_URL = "curseforge.com/wow/addons/kina-gold-farming-intelligence"
function S.NewestHeard()
  local best, from, at
  for _, a in pairs(db().authors or {}) do
    local b = tonumber(a.build)
    if b and not a.dev and b > (C.BUILD or 0) and b <= (C.BUILD or 0) + BUILD_JUMP and C.Now() - (a.seen or 0) < 14 * 86400 and (not best or b > best.build) then
      best = { build = b, ver = a.ver, who = a.name, seen = a.seen }
    end
  end
  return best
end
function S.UpdateText()
  local u = C.settings and C.settings.updCheck
  if not u then return "asks the Kina users in your group and guild which version they run" end
  if u.ver then return "|cffffc54aKina " .. u.ver .. " is out|r (you have " .. tostring(C.version) .. "): " .. C.UPDATE_URL end
  return "|cff7CFC00up to date|r as of " .. (date and date("%b %d %H:%M", u.t) or "") .. " (" .. (u.n or 0) .. " Kina users checked)"
end
function S.CheckUpdates()
  if not db().opts.enabled then C.Print("turn on data sharing to check for updates (Settings > Data sharing)."); return end
  S.Announce(true)
  C.Print("checking for a newer Kina with the Kina users in your group and guild...")
  local function done()
    local n = 0
    for _, a in pairs(db().authors or {}) do if C.Now() - (a.seen or 0) < 14 * 86400 then n = n + 1 end end
    local best = S.NewestHeard()
    C.settings.updCheck = { t = C.Now(), n = n, ver = best and best.ver or nil }
    if best then
      C.Print(string.format("|cffffc54aA newer Kina is out: %s|r (you have %s; %s runs it). Update with the CurseForge app, or download it from %s, replace the Kina folder and /reload.",
        tostring(best.ver or ("build " .. best.build)), tostring(C.version), tostring(best.who or "a Kina user"), C.UPDATE_URL))
    elseif n == 0 then
      C.Print("no other Kina users to ask right now. The CurseForge app shows Kina updates, or check " .. C.UPDATE_URL .. ".")
    else
      C.Print(string.format("|cff7CFC00Kina %s is up to date|r: none of the %d Kina users you've seen lately runs a newer one.", tostring(C.version), n))
    end
    if C.RefreshSettings then pcall(C.RefreshSettings) end
  end
  if C.After then C.After(6, done) else done() end
end



S.kinds = {}
S.InMyGroup, S.GroupChannel = inMyGroup, groupChannel
function S.UID() return db().uid end
function S.Send(msg, channel, target)
  if not db().opts.enabled or not channel then return false end
  enqueue(msg, channel, target, true)
  return true
end
function S.SendTamper(label)
  if not db().opts.enabled then return end
  local ch = groupChannel()
  if ch then enqueue(table.concat({ "T", db().uid, "", "tmp", "0", ((tostring(label or "")):gsub("|", "")) }, "|"), ch, nil, true) end
end

function S.SendClock(to, secs, ref)
  do return end
  if not db().opts.enabled then return end
  local ch = groupChannel()
  if not ch then return end
  enqueue(table.concat({ "T", db().uid, to or "", "clk", tostring(math.floor(secs or 0)), ((tostring(ref or "")):gsub("|", "")) }, "|"), ch, nil, false)
end

function S.SendVouch(to, kind, ref)
  if not db().opts.enabled then return end
  local ch = groupChannel()
  local msg = table.concat({ "T", db().uid, to or "", "vch", tostring(math.floor(kind or 1)), ((tostring(ref or "")):gsub("|", "")) }, "|")
  if ch then enqueue(msg, ch, nil, true) else enqueue(msg, "WHISPER", to) end
end

function S.SendVouchAck(to, ref)
  if not db().opts.enabled then return end
  local ch = groupChannel()
  local msg = table.concat({ "T", db().uid, to or "", "vca", "0", ((tostring(ref or "")):gsub("|", "")) }, "|")
  if ch then enqueue(msg, ch, nil, true) end
end
function S.SendForgiveAck(to, ref, kind)
  do return end
  local ch = groupChannel()

  local ack = ({ plea = "pla", ext = "exa", dsp = "dsa" })[kind or ""] or "fga"
  local msg = table.concat({ "T", db().uid, to or "", ack, "0", ((tostring(ref or "")):gsub("|", "")) }, "|")
  if ch then enqueue(msg, ch, nil, true)
  elseif db().opts.guild and C.GuildOnline and C.GuildOnline(to) then enqueue(msg, "GUILD", nil, true) end
end

function S.SendUse(id, n)
  local ch = groupChannel()
  if not ch or not db().opts.enabled or not (C.GroupSize and C.GroupSize() > 1) then return end
  enqueue(table.concat({ "U", db().uid, b36(id), b36(n or 1) }, "|"), ch, nil, true)
end

function S.SendFarmEdit(kind, id, n, who, on)
  local ch = groupChannel()
  if not ch or not db().opts.enabled or not (C.GroupSize and C.GroupSize() > 1) then return end
  enqueue(table.concat({ "X", db().uid, kind, b36(id), b36(n or 1), on and "1" or "0", who or "" }, "|"), ch, nil, true)
end


function S.SendSplit(by)
  local ch = groupChannel()
  if not ch or not db().opts.enabled then return end
  local parts = {}
  for who, v in pairs(by) do parts[#parts + 1] = (who:gsub("[|;=]", "")) .. "=" .. (v < 0 and "-" or "") .. b36(math.floor(math.abs(v) + 0.5)) end
  enqueue("Y|" .. db().uid .. "|" .. table.concat(parts, ";"), ch)
end

function S.SendFarm(s)
  local ch = groupChannel()
  if not ch or not db().opts.enabled then return end
  enqueue(table.concat({ "F", db().uid, b36(s.start or 0), b36(s.stop or 0), b36(math.max(0, s.myIncome or 0)) }, "|"), ch)
end


function S.Sources()
  if snapshots and snapshots.ownT ~= C.market.scanTime then snapshots = nil end
  local out = {}
  for _, s in ipairs(snapshots or buildSnapshots()) do
    local n = 0
    for _ in pairs(s.items) do n = n + 1 end
    out[#out + 1] = { name = s.name, t = s.t, items = n }
  end
  return out
end

C.On("INIT", function()
  db()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    for _, lp in ipairs(S.LANES) do C_ChatInfo.RegisterAddonMessagePrefix(lp) end
  end
  frame:RegisterEvent("CHAT_MSG_ADDON")
  frame:RegisterEvent("GROUP_ROSTER_UPDATE")
  groupSize = GetNumGroupMembers and GetNumGroupMembers() or 0

  if C.OnMarket then C.OnMarket(function() S.InvalidateMarket(); S.Announce(true) end) end
  C.After(15, function() S.Announce(true) end)
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(HELLO_EVERY, C.Safe("hello timer", function() S.InvalidateMarket(); S.Announce(false) end))

    local lastV
    C_Timer.NewTicker(120, C.Safe("loot news", function()
      local v = S.StampLoot()
      if lastV and v ~= lastV then S.Announce(true) end
      lastV = v
    end))

    C_Timer.NewTicker(600, C.Safe("digest", function()
      if db().opts.guild and IsInGuild and IsInGuild() then S.SendDigest("GUILD") end
    end))
    C_Timer.NewTicker(120, C.Safe("share timer", function()
      local now = GetTime()
      for key, b in pairs(incoming) do if now - b.time > 600 then incoming[key] = nil end end
    end))
  end
end)


function S.Command(rest)
  local d = db()
  local cmd = (rest or ""):lower():match("^(%S*)")
  if cmd == "on" or cmd == "off" then
    d.opts.enabled = (cmd == "on"); S.InvalidateMarket()
    C.Print("sharing with other Kina users: " .. (d.opts.enabled and "on" or "off"))
  elseif cmd == "guild" then
    d.opts.guild = not d.opts.guild; d.opts.guildOptOut = true
    C.Print("share with guild too: " .. (d.opts.guild and "on" or "off"))
  elseif cmd == "verbose" then
    d.opts.verbose = not d.opts.verbose
    C.Print("announce received data in chat: " .. (d.opts.verbose and "on" or "off"))
  elseif cmd == "now" or cmd == "sync" then
    wipe(lastReply); wipe(requested)
    local used = S.Announce(true)
    C.Print(#used == 0 and "share: not in a group" .. (d.opts.guild and " or guild" or "") .. ", nobody to sync with."
      or ("share: asking " .. table.concat(used, " and ") .. " for new data."))

    if #used > 0 then
      S.syncHeard = {}
      C.After(15, function()
        local names = {}
        for nm in pairs(S.syncHeard or {}) do names[#names + 1] = C.Books and C.Books.Name and C.Books.Name(nm) or nm end
        S.syncHeard = nil
        if #names == 0 then C.Print("share: nobody answered. Is data sharing on for them (Kina > Settings)?")
        else
          local p = S.Progress and S.Progress()
          C.Print("share: " .. table.concat(names, ", ") .. " answered." .. (p and (p.dir == "in" and " Getting a newer scan now, watch the scan bar." or " Sending your scan now, watch the scan bar.") or " Prices are already up to date."))
        end
      end)
    end
  elseif cmd == "forget" then
    d.authors = {}; S.InvalidateMarket()
    C.Print("share: forgot all data received from other players.")
  else
    local authors, scans, mobs, sessionFrom = 0, 0, 0, 0
    local mk, now = C.MarketKey(), C.Now()
    for _, a in pairs(d.authors) do
      authors = authors + 1
      if a.market and a.market.mkey == mk and now - (a.market.t or 0) < MARKET_MAX_AGE then scans = scans + 1 end
      for _ in pairs(a.loot and a.loot.npcs or {}) do mobs = mobs + 1 end
    end
    for _ in pairs(received) do sessionFrom = sessionFrom + 1 end
    C.Print(string.format("sharing %s%s: data from %d players (%d current AH scans, %d mob records); %d players synced this session. %d messages queued.",
      d.opts.enabled and "on" or "off", d.opts.guild and " (+guild)" or "", authors, scans, mobs, sessionFrom, #queue))
    C.Print("sharing options are on the Settings tab.")
  end
end


C.On("PLAYER_ENTERING_WORLD", function()
  local d = db()
  if d.opts.guildNote and IsInGuild and IsInGuild() then
    d.opts.guildNote = nil
    C.After(8, function()
      C.Print("now sharing AH prices and drop data with Kina users in your guild (never your gold). Turn it off in Settings > \"Also share with my guild\" or /kina share guild.")
    end)
  end
end)
