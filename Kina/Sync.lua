-- Kina 2.3.0: your progress on two PCs (Taylor, Dec 5: "I need significant upgrades to the two
-- pc system, not everyone will have the ability to script a google drive sync folder").
--
-- WoW gives addons no way to read files, so each PC only ever sees its own saved data. Kina
-- keeps a small copy of what matters (Renown and the rest of your season, your streak, farm
-- history, cards' kill counts, the commendations you gave, the items you keep) in its own
-- little file, Kina_Sync.lua (the Kina_Sync folder that comes with Kina). Two ways carry it:
--
--   * automatic: the Kina Sync program (on both PCs) copies each PC's file through your cloud
--     folder while WoW is closed; Kina reads the other PC's copy at login (KinaSyncIn)
--   * by hand: /kina export gives a code to copy, /kina import on the other PC takes it
--
-- Merging only ever adds or raises: the higher Renown, Kina XP, gold and kill counts, every
-- farm and commendation from both, the streak with the newest day. Nothing is deleted, so
-- merging twice changes nothing, and /kina sync undo puts back what you had before the last
-- merge. A copy whose checksum doesn't match (half-uploaded, edited, damaged) is skipped.
local _, C = ...
local Y = {}
C.Sync = Y
Y.VERSION = 1
Y.MAX_RENOWN = 10000000

------------------------------------------------------------------ a fixed text form
-- Tables of strings, numbers and booleans, keys sorted, numbers rounded to 4 places, so the
-- same data always writes the same text (that's what the checksum is taken over).
local function round(n)
  if n ~= n or n == math.huge or n == -math.huge then return 0 end
  if n == math.floor(n) then return n end
  return math.floor(n * 10000 + 0.5) / 10000
end
local function numText(n)
  n = round(n)
  if n == math.floor(n) and math.abs(n) < 1e15 then return string.format("%d", n) end
  local s = string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", "")
  return s
end
local function ser(v, out)
  local t = type(v)
  if t == "number" then out[#out + 1] = numText(v)
  elseif t == "string" then out[#out + 1] = string.format("%q", v):gsub("\\\n", "\\n")
  elseif t == "boolean" then out[#out + 1] = v and "true" or "false"
  elseif t == "table" then
    local keys = {}
    for k, x in pairs(v) do
      local kt, xt = type(k), type(x)
      if (kt == "string" or kt == "number") and (xt == "string" or xt == "number" or xt == "boolean" or xt == "table") then keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b)
      local ta, tb = type(a), type(b)
      if ta ~= tb then return ta == "number" end
      return a < b
    end)
    out[#out + 1] = "{"
    for i, k in ipairs(keys) do
      if i > 1 then out[#out + 1] = "," end
      out[#out + 1] = "["; ser(k, out); out[#out + 1] = "]="; ser(v[k], out)
    end
    out[#out + 1] = "}"
  else out[#out + 1] = "false" end
end
function Y.Ser(v) local out = {}; ser(v, out); return table.concat(out) end

-- reading it back: only that form (never run as code)
local function parse(s)
  local i, n = 1, #s
  local value
  local function ws() while i <= n and s:sub(i, i):match("%s") do i = i + 1 end end
  local function str()
    local q = s:sub(i, i); i = i + 1
    local buf = {}
    while i <= n do
      local c = s:sub(i, i)
      if c == q then i = i + 1; return table.concat(buf) end
      if c == "\\" then
        local d = s:sub(i + 1, i + 1)
        if d == "n" then buf[#buf + 1] = "\n"; i = i + 2
        elseif d == "r" then buf[#buf + 1] = "\r"; i = i + 2
        elseif d == "t" then buf[#buf + 1] = "\t"; i = i + 2
        elseif d:match("%d") then
          local num = s:match("^%d%d?%d?", i + 1); buf[#buf + 1] = string.char(tonumber(num) % 256); i = i + 1 + #num
        else buf[#buf + 1] = d; i = i + 2 end
      else buf[#buf + 1] = c; i = i + 1 end
    end
    error("unfinished text")
  end
  function value(depth)
    if depth > 12 then error("too deep") end
    ws()
    local c = s:sub(i, i)
    if c == "{" then
      i = i + 1
      local t = {}
      ws()
      if s:sub(i, i) == "}" then i = i + 1; return t end
      while true do
        ws()
        if s:sub(i, i) ~= "[" then error("expected [") end
        i = i + 1
        local k = value(depth + 1)
        ws(); if s:sub(i, i + 1) ~= "]=" then error("expected ]=") end
        i = i + 2
        if type(k) ~= "string" and type(k) ~= "number" then error("bad key") end
        t[k] = value(depth + 1)
        ws()
        local d = s:sub(i, i)
        if d == "," then i = i + 1 elseif d == "}" then i = i + 1; return t else error("expected , or }") end
      end
    elseif c == '"' or c == "'" then return str()
    elseif s:sub(i, i + 3) == "true" then i = i + 4; return true
    elseif s:sub(i, i + 4) == "false" then i = i + 5; return false
    else
      local num = s:match("^%-?%d+%.?%d*", i)
      if not num then error("unexpected " .. c) end
      i = i + #num
      return tonumber(num)
    end
  end
  local ok, v = pcall(value, 0)
  if not ok then return nil, v end
  ws()
  if i <= n then return nil, "extra text" end
  return v
end
Y.Parse = parse

------------------------------------------------------------------ base64 (export codes)
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DEC = {}
for k = 1, 64 do DEC[B64:sub(k, k)] = k - 1 end
function Y.Enc(s)
  local out = {}
  for k = 1, #s, 3 do
    local a, b, c = s:byte(k, k + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    local c1, c2 = math.floor(n / 262144) % 64, math.floor(n / 4096) % 64
    local c3, c4 = math.floor(n / 64) % 64, n % 64
    out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
      .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
  end
  return table.concat(out)
end
function Y.Dec(s)
  s = tostring(s or ""):gsub("[^%w%+/=]", "")
  if #s % 4 ~= 0 then return nil end
  local out = {}
  for k = 1, #s, 4 do
    local q = { s:byte(k, k + 3) }
    local v, pad = {}, 0
    for j = 1, 4 do
      local ch = string.char(q[j])
      if ch == "=" then v[j] = 0; pad = pad + 1
      else v[j] = DEC[ch]; if not v[j] then return nil end end
    end
    local n = v[1] * 262144 + v[2] * 4096 + v[3] * 64 + v[4]
    local a, b, c = math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256
    out[#out + 1] = string.char(a) .. (pad < 2 and string.char(b) or "") .. (pad < 1 and string.char(c) or "")
  end
  return table.concat(out)
end

------------------------------------------------------------------ what's carried
local function hash(s) return (C.SyncCore and C.SyncCore.Hash and C.SyncCore.Hash(s)) or "0" end
local function realm() return (C.db and C.db.profileRealm) or (C.Realm and C.Realm()) or "?" end
local function copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = copy(v) end
  return o
end
Y.Copy = copy

-- this profile's progress, as plain tables (withLoot: the cards' kill counts too, the
-- full drop records of every mob you've killed: the program carries those, a code doesn't)
function Y.Collect(withLoot)
  local d = C.db
  local data = { prog = {}, streak = copy(d.streak), farmHist = copy(d.farmHist) or {},
    keep = copy(d.keep) or {}, vouch = { given = copy(d.vouch and d.vouch.given) or {}, closed = copy(d.vouch and d.vouch.closed) or {} } }
  for sid, st in pairs(type(d.prog) == "table" and d.prog or {}) do
    if type(st) == "table" then
      data.prog[sid] = { renown = st.renown, xp = st.xp, hours = st.hours, gold = st.gold,
        kills = copy(st.kills) or {}, best = copy(st.best) or {} }
    end
  end
  -- 2.5.11 (Taylor: "i responded to him hours ago, its not showing up on this character"): feedback
  -- conversations live in each PC's own saved data; a reply written on one PC now reaches the other
  data.fb = {}
  local fb = type(d.feedback) == "table" and type(d.feedback.threads) == "table" and d.feedback.threads or {}
  for key, th in pairs(fb) do
    if type(th) == "table" and type(th.msgs) == "table" and #th.msgs > 0 then
      local msgs = {}
      for i, m in ipairs(th.msgs) do
        if type(m) == "table" then msgs[i] = { mine = m.mine and true or false, t = m.t, text = m.text, got = m.got and true or false, sent = m.sent and true or false, seq = m.seq } end
      end
      data.fb[key] = { id = th.id, with = th.with, started = th.started, done = th.done and true or false, doneT = th.doneT, msgs = msgs, gotMarks = copy(th.got) or {} }
    end
  end
  if withLoot then
    -- 2.5.32 (Taylor, on the Crafts page: "this is missing so much actual data. I don't have any
    -- sapper charges on me, all of them were sold already"): what you crafted, bought, listed and
    -- sold on one PC belongs on the other's Crafts page too. The last 45 days of this PC's own trades
    -- (not ones that came from the other PC) go with the program's copy.
    data.trades = {}
    local cut = ((C.Now and C.Now()) or 0) - 45 * 86400
    for _, e in ipairs(type(d.ledger) == "table" and type(d.ledger.trades) == "table" and d.ledger.trades or {}) do
      if type(e) == "table" and not e.pc and (tonumber(e.t) or 0) >= cut then
        local c = {}
        for k, v in pairs(e) do
          local tv = type(v)
          if tv == "string" or tv == "number" or tv == "boolean" then c[k] = v
          elseif tv == "table" and k == "used" then c.used = copy(v) end
        end
        data.trades[#data.trades + 1] = c
      end
    end
    data.loot = {}
    for npc, r in pairs(type(d.loot) == "table" and d.loot or {}) do
      if type(r) == "table" and ((r.kills or 0) > 0 or (r.looted or 0) > 0) then data.loot[npc] = copy(r) end
    end
  end
  return data
end

-- the snapshot: who, which realm, when, and a checksum over the data's fixed text
function Y.Snapshot(withLoot)
  local text = Y.Ser(Y.Collect(withLoot))
  -- (the data as its fixed text reads back: numbers already rounded, so WoW writing and
  -- reading the file can't move them and break the checksum)
  local data = parse(text) or {}
  return { v = Y.VERSION, pc = Y.PC(), realm = realm(), t = (C.Now and C.Now()) or 0,
    build = C.BUILD, sum = hash(text), data = data }
end
function Y.Check(snap)
  if type(snap) ~= "table" or type(snap.data) ~= "table" then return false, "not a Kina sync copy" end
  if (tonumber(snap.v) or 0) > Y.VERSION then return false, "made by a newer Kina: update this one" end
  if hash(Y.Ser(snap.data)) ~= snap.sum then return false, "its checksum doesn't match (damaged or edited)" end
  return true
end

------------------------------------------------------------------ the file (Kina_Sync)
-- KinaSyncOut = { pc, seq, realms = { [realm] = snapshot } }   (this PC writes it)
-- KinaSyncIn  = { [pc] = that PC's KinaSyncOut, ... }            (the program fills it)
local function out()
  if type(KinaSyncOut) ~= "table" then KinaSyncOut = {} end
  local o = KinaSyncOut
  if type(o.realms) ~= "table" then o.realms = {} end
  return o
end
function Y.PC()
  local o = out()
  if type(o.pc) ~= "string" or #o.pc < 6 then
    local seed = math.floor(((GetTime and GetTime()) or 0) * 1000) + ((C.Now and C.Now()) or 0)
    local s = {}
    for k = 1, 10 do
      seed = (seed * 1103515245 + 12345 + (math.random and math.random(0, 1000) or k)) % 2147483648
      local v = seed % 36
      s[k] = ("0123456789abcdefghijklmnopqrstuvwxyz"):sub(v + 1, v + 1)
    end
    o.pc = table.concat(s)
  end
  return o.pc
end
-- written when you log out or reload (and after each merge), so it's never older than KinaDB
function Y.WriteOut()
  if not C.db then return end
  local o = out()
  local snap = Y.Snapshot(true)
  o.seq = (tonumber(o.seq) or 0) + 1
  snap.seq = o.seq
  o.realms[snap.realm] = snap
  o.v = Y.VERSION
  return snap
end
function Y.Installed() return type(KinaSyncOut) == "table" or (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Kina_Sync")) or false end

------------------------------------------------------------------ merging
local function seen()
  C.db.syncSeen = type(C.db.syncSeen) == "table" and C.db.syncSeen or {}
  return C.db.syncSeen
end
local function num(v) return tonumber(v) or 0 end
local function up(t, k, v)
  v = tonumber(v)
  if v and v > num(t[k]) then t[k] = v; return true end
  return false
end

-- merge one snapshot's data into this profile. Returns a summary of what went up.
function Y.Merge(data)
  local d = C.db
  local sum = { renownFrom = nil, renownTo = nil, farms = 0, kills = 0, mobs = 0, commends = 0, keep = 0, streak = false }
  if type(data) ~= "table" then return sum end
  -- undo point (one: the state before the latest merge)
  d.syncUndo = { t = (C.Now and C.Now()) or 0, realm = realm(), prog = copy(d.prog), streak = copy(d.streak), farmHist = copy(d.farmHist),
    keep = copy(d.keep), vgiven = copy(d.vouch and d.vouch.given), vclosed = copy(d.vouch and d.vouch.closed), loot = {} }
  -- season progress: every number takes the higher
  d.prog = type(d.prog) == "table" and d.prog or {}
  local cur = C.Season and C.Season.id or "S1"
  for sid, ps in pairs(type(data.prog) == "table" and data.prog or {}) do
    if type(sid) == "string" and type(ps) == "table" then
      local st = d.prog[sid]
      if type(st) ~= "table" then
        st = (C.Progress and sid == cur) and C.Progress.State(sid) or { renown = 0, xp = 0, hours = 0, gold = 0, kills = {}, farms = {}, best = {} }
        d.prog[sid] = st
      end
      local before = num(st.renown)
      if num(ps.renown) <= Y.MAX_RENOWN and up(st, "renown", ps.renown) and sid == cur then
        sum.renownFrom, sum.renownTo = before, st.renown
      end
      if num(ps.xp) <= Y.MAX_RENOWN then up(st, "xp", ps.xp) end
      up(st, "hours", ps.hours); up(st, "gold", ps.gold)
      st.kills = type(st.kills) == "table" and st.kills or {}
      for id, k in pairs(type(ps.kills) == "table" and ps.kills or {}) do if up(st.kills, id, k) then sum.kills = sum.kills + 1 end end
      st.best = type(st.best) == "table" and st.best or {}
      for k, v in pairs(type(ps.best) == "table" and ps.best or {}) do up(st.best, k, v) end
    end
  end
  -- the streak: both PCs' logins are one run (2.4.2: logins, 24h half, 48h gone). The newest
  -- save wins; if the newer one restarted while the older one was still alive when the newer
  -- run began, the two join up.
  local ks, mine = data.streak, d.streak
  if type(ks) == "table" and (tonumber(ks.last) or tonumber(ks.seen)) then
    local P = C.Progress
    local seenOf = P and P.StreakSeen or function(k) return tonumber(k.seen) or 0 end
    local function cp(k) return { days = num(k.days), half = k.half and true or false, halfRun = num(k.halfRun), last = num(k.last), seen = seenOf(k) } end
    local a = cp(ks)
    if type(mine) ~= "table" or not (tonumber(mine.last) or tonumber(mine.seen)) then d.streak = a; sum.streak = true
    else
      local m = cp(mine)
      local old, new = m, a
      if num(a.seen) <= num(m.seen) then old, new = a, m end
      local best = new
      -- when the newer run began: the start of its first day
      local startDay = num(new.last) - math.max(1, num(new.days)) + 1
      local away = startDay * 86400 + ((C.DayOffset) or 0) - num(old.seen)
      if num(old.seen) > 0 and away <= 48 * 3600 then
        local overlap = (startDay <= num(old.last)) and (num(old.last) - startDay + 1) or 0
        local j = cp(new)
        j.days = math.max(num(new.days), num(old.days) + num(new.days) - overlap)
        if away > 24 * 3600 and num(new.days) < 2 then j.half, j.halfRun = true, num(new.days) end
        if j.days > num(new.days) then best = j end
      end
      if best.days ~= m.days or best.seen ~= m.seen or best.half ~= m.half then
        d.streak = best; sum.streak = true
      end
    end
  end
  -- farm history, items you keep, commendations given: every entry from both
  d.farmHist = type(d.farmHist) == "table" and d.farmHist or {}
  for k, e in pairs(type(data.farmHist) == "table" and data.farmHist or {}) do
    if type(e) == "table" and d.farmHist[k] == nil then d.farmHist[k] = copy(e); sum.farms = sum.farms + 1 end
  end
  d.keep = type(d.keep) == "table" and d.keep or {}
  for id, v in pairs(type(data.keep) == "table" and data.keep or {}) do
    if v and d.keep[id] == nil then d.keep[id] = v; sum.keep = sum.keep + 1 end
  end
  local vg = type(data.vouch) == "table" and data.vouch or {}
  d.vouch = type(d.vouch) == "table" and d.vouch or { given = {}, got = {} }
  d.vouch.given = type(d.vouch.given) == "table" and d.vouch.given or {}
  d.vouch.closed = type(d.vouch.closed) == "table" and d.vouch.closed or {}
  local have = {}
  for _, g in ipairs(d.vouch.given) do if type(g) == "table" then have[tostring(g.ref) .. "|" .. tostring(g.kind)] = true end end
  for _, g in ipairs(type(vg.given) == "table" and vg.given or {}) do
    local key = type(g) == "table" and (tostring(g.ref) .. "|" .. tostring(g.kind))
    if key and not have[key] then d.vouch.given[#d.vouch.given + 1] = copy(g); have[key] = true; sum.commends = sum.commends + 1 end
  end
  for k, v in pairs(type(vg.closed) == "table" and vg.closed or {}) do
    if tonumber(v) and num(v) > num(d.vouch.closed[k]) then d.vouch.closed[k] = v end
  end
  -- feedback conversations: every message from both PCs, oldest first (a message is the same one
  -- when its side, time and text match); "got" from either side stands
  if type(data.fb) == "table" then
    d.feedback = type(d.feedback) == "table" and d.feedback or {}
    d.feedback.threads = type(d.feedback.threads) == "table" and d.feedback.threads or {}
    local T = d.feedback.threads
    for key, th in pairs(data.fb) do
      if type(key) == "string" and type(th) == "table" and type(th.msgs) == "table" then
        local loc = T[key]
        if type(loc) ~= "table" then
          loc = { id = th.id, with = th.with, started = th.started, msgs = {}, unread = 0, done = th.done or nil, doneT = th.doneT }
          T[key] = loc
        end
        loc.msgs = type(loc.msgs) == "table" and loc.msgs or {}
        local have = {}
        for _, m in ipairs(loc.msgs) do have[tostring(m.mine) .. "|" .. tostring(m.t) .. "|" .. tostring(m.text)] = m end
        local added = false
        for _, m in ipairs(th.msgs) do
          if type(m) == "table" and type(m.text) == "string" then
            local k = tostring(m.mine) .. "|" .. tostring(m.t) .. "|" .. m.text
            local cur = have[k]
            if cur then
              if m.got then cur.got = true end
              if m.sent then cur.sent = true end
            else
              -- (a copy from the other PC is already on its way from there: this PC never sends it again)
              loc.msgs[#loc.msgs + 1] = { mine = m.mine, t = m.t, text = m.text, got = m.got or nil, sent = true, fromSync = true, seq = m.seq }
              added = true
              sum.feedback = (sum.feedback or 0) + 1
            end
          end
        end
        if added then table.sort(loc.msgs, function(a, b) return (tonumber(a.t) or 0) < (tonumber(b.t) or 0) end) end
        -- 2.5.21: resolved or reopened, whichever happened last on either PC
        -- (older saves have no time: a resolve still carries over, as before)
        local rt, lt = tonumber(th.doneT), tonumber(loc.doneT)
        if rt and (not lt or rt > lt) then loc.done = th.done and true or nil; loc.doneT = rt
        elseif not rt and th.done and not lt then loc.done = true end
        -- (what the other PC already received, so a message carried here again isn't added twice)
        loc.got = type(loc.got) == "table" and loc.got or {}
        for mk, v in pairs(type(th.gotMarks) == "table" and th.gotMarks or {}) do if v then loc.got[mk] = true end end
      end
    end
  end
  -- 2.5.32: the other PC's trades, each once (the same kind, item, time, count and gold is the same
  -- trade), in time order; marked so they're never sent back
  if type(data.trades) == "table" and #data.trades > 0 then
    d.ledger = type(d.ledger) == "table" and d.ledger or {}
    d.ledger.trades = type(d.ledger.trades) == "table" and d.ledger.trades or {}
    local list = d.ledger.trades
    local function key(e) return tostring(e.kind) .. "|" .. tostring(e.id) .. "|" .. tostring(math.floor(tonumber(e.t) or 0)) .. "|" .. tostring(e.qty) .. "|" .. tostring(e.total) end
    local have = {}
    for _, e in ipairs(list) do if type(e) == "table" then have[key(e)] = true end end
    local added = 0
    for _, e in ipairs(data.trades) do
      if type(e) == "table" and type(e.kind) == "string" and tonumber(e.t) and not have[key(e)] then
        local c = copy(e); c.pc = true
        list[#list + 1] = c; have[key(e)] = true; added = added + 1
      end
    end
    if added > 0 then
      table.sort(list, function(a, b) return (tonumber(a.t) or 0) < (tonumber(b.t) or 0) end)
      while #list > (C.LEDGER_MAX or 8000) do table.remove(list, 1) end
      if C.Batches and C.Batches.Forget then C.Batches.Forget() end
      sum.trades = added
    end
  end
  -- cards: a mob's whole record from the PC that has looted it more (its kill count and
  -- its drops belong together; adding just kills would skew the drop rates)
  d.loot = type(d.loot) == "table" and d.loot or {}
  for npc, r in pairs(type(data.loot) == "table" and data.loot or {}) do
    local mineR = d.loot[npc]
    if type(r) == "table" and (type(mineR) ~= "table" or num(r.looted) > num(mineR.looted)
        or (num(r.looted) == num(mineR.looted) and num(r.kills) > num(mineR.kills))) then
      d.syncUndo.loot[npc] = mineR and copy(mineR) or false
      local nr = copy(r)
      nr.items = type(nr.items) == "table" and nr.items or {}
      nr.ppItems = type(nr.ppItems) == "table" and nr.ppItems or {}
      nr.skinItems = type(nr.skinItems) == "table" and nr.skinItems or {}
      d.loot[npc] = nr
      sum.mobs = sum.mobs + 1
    end
  end
  return sum
end

function Y.Undo()
  local d = C.db
  local u = d and d.syncUndo
  if type(u) ~= "table" then C.Print("Kina sync: nothing to undo."); return false end
  if u.realm and u.realm ~= realm() then C.Print("Kina sync: the last merge was on " .. tostring(u.realm) .. ": undo it there."); return false end
  d.prog, d.streak, d.farmHist, d.keep = u.prog, u.streak, u.farmHist, u.keep
  d.vouch = type(d.vouch) == "table" and d.vouch or { given = {}, got = {} }
  d.vouch.given, d.vouch.closed = u.vgiven or {}, u.vclosed or {}
  for npc, r in pairs(u.loot or {}) do d.loot[npc] = r or nil end
  d.syncUndo = nil
  C.Print("Kina sync: put back what you had before the last merge.")
  if C.Log then pcall(C.Log, "sync", "undo") end
  return true
end

local function say(sum, from)
  local bits = {}
  if sum.renownTo then bits[#bits + 1] = string.format("Renown %d -> %d", math.floor(sum.renownFrom or 0), math.floor(sum.renownTo)) end
  if sum.farms > 0 then bits[#bits + 1] = sum.farms .. " farm" .. (sum.farms == 1 and "" or "s") end
  if sum.mobs > 0 then bits[#bits + 1] = sum.mobs .. " mob record" .. (sum.mobs == 1 and "" or "s") end
  if sum.commends > 0 then bits[#bits + 1] = sum.commends .. " commendation" .. (sum.commends == 1 and "" or "s") end
  if sum.keep > 0 then bits[#bits + 1] = sum.keep .. " kept item" .. (sum.keep == 1 and "" or "s") end
  if sum.streak then bits[#bits + 1] = "your streak" end
  if (sum.trades or 0) > 0 then bits[#bits + 1] = sum.trades .. " trades for your Crafts page" end
  if #bits == 0 then return false end
  C.Print("|cffffc54aKina sync:|r " .. from .. ": " .. table.concat(bits, ", ") .. ". (/kina sync undo puts it back)")
  return true
end

-- at login: every other PC's copy for this realm that's new since we last took it
function Y.ReadIn()
  if not C.db or type(KinaSyncIn) ~= "table" then return 0 end
  local mypc, r, taken = Y.PC(), realm(), 0
  local s = seen()
  for pc, o in pairs(KinaSyncIn) do
    local snap = type(o) == "table" and type(o.realms) == "table" and o.realms[r]
    if pc ~= mypc and type(snap) == "table" then
      local key = tostring(pc) .. "|" .. r
      local seq = tonumber(snap.seq) or 0
      if seq > (tonumber(s[key]) or 0) then
        local ok, why = Y.Check(snap)
        if ok then
          local sum = Y.Merge(snap.data)
          s[key] = seq
          taken = taken + 1
          say(sum, "from your other PC")
          if C.Log then pcall(C.Log, "sync", "in", pc, seq) end
        else
          s[key] = seq -- (once: don't warn at every login)
          C.Print("|cffff8040Kina sync:|r skipped your other PC's copy: " .. tostring(why) .. ".")
        end
      end
    end
  end
  if taken > 0 then
    pcall(Y.WriteOut)
    if C.Board and C.Board.SendMine and C.After then C.After(15, function() pcall(C.Board.SendMine) end) end
  end
  return taken
end

------------------------------------------------------------------ by hand: codes
Y.CODE_TAG = "KINA1:"
function Y.ExportCode()
  local snap = Y.Snapshot(false)
  return Y.CODE_TAG .. Y.Enc(Y.Ser(snap))
end
function Y.ImportCode(code)
  code = tostring(code or ""):gsub("%s", "")
  if code:sub(1, #Y.CODE_TAG) ~= Y.CODE_TAG then return false, "that isn't a Kina export code (it starts with " .. Y.CODE_TAG .. ")" end
  local text = Y.Dec(code:sub(#Y.CODE_TAG + 1))
  if not text then return false, "the code is cut short or has a typo: copy all of it" end
  local snap, err = parse(text)
  if not snap then return false, "the code is damaged (" .. tostring(err) .. ")" end
  local ok, why = Y.Check(snap)
  if not ok then return false, why end
  if snap.realm and snap.realm ~= realm() then
    return false, "that code is for " .. tostring(snap.realm) .. ": log in there to import it"
  end
  if snap.pc == Y.PC() then return false, "that code came from this PC" end
  local sum = Y.Merge(snap.data)
  if not say(sum, "from your code") then C.Print("|cffffc54aKina sync:|r the code had nothing newer than this PC.") end
  if C.Log then pcall(C.Log, "sync", "import", snap.pc) end
  pcall(Y.WriteOut)
  if C.Board and C.Board.SendMine and C.After then C.After(5, function() pcall(C.Board.SendMine) end) end
  return true
end

-- the box: a code to copy, or a place to paste one
local box
local function makeBox()
  if box then return box end
  box = CreateFrame("Frame", "KinaSyncBox", UIParent, "BasicFrameTemplateWithInset")
  box:SetSize(520, 300); box:SetPoint("CENTER"); box:SetFrameStrata("DIALOG"); box:EnableMouse(true)
  if box.TitleText then box.TitleText:SetText("Kina sync") end
  box.note = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  box.note:SetPoint("TOPLEFT", 16, -32); box.note:SetWidth(488); box.note:SetJustifyH("LEFT")
  local sf = CreateFrame("ScrollFrame", "KinaSyncBoxScroll", box, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 16, -78); sf:SetPoint("BOTTOMRIGHT", -34, 46)
  local eb = CreateFrame("EditBox", "KinaSyncBoxEdit", sf)
  eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFontObject("GameFontHighlightSmall"); eb:SetWidth(460)
  eb:SetMaxLetters(0)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); box:Hide() end)
  sf:SetScrollChild(eb)
  box.edit = eb
  box.go = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
  box.go:SetSize(140, 22); box.go:SetPoint("BOTTOMRIGHT", -16, 14)
  box.close = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
  box.close:SetSize(100, 22); box.close:SetPoint("RIGHT", box.go, "LEFT", -8, 0); box.close:SetText("Close")
  box.close:SetScript("OnClick", function() box:Hide() end)
  return box
end
function Y.ShowExport()
  local b = makeBox()
  local code = Y.ExportCode()
  b.note:SetText("Copy this code (Ctrl+A, then Ctrl+C), then on your other PC type |cffffc54a/kina import|r and paste it (Ctrl+V).\n"
    .. "It carries your Renown, season, streak, farms, commendations given and kept items. Not cards: the Kina Sync program carries those.")
  b.edit:SetText(code); b.edit:HighlightText(); b.edit:SetFocus()
  b.go:SetText("Select all"); b.go:SetScript("OnClick", function() b.edit:SetFocus(); b.edit:HighlightText() end)
  b:Show()
  return code
end
function Y.ShowImport()
  local b = makeBox()
  b.note:SetText("Paste the code from |cffffc54a/kina export|r on your other PC (Ctrl+V), then press Import.\n"
    .. "Kina only ever raises your numbers and adds what's missing; /kina sync undo puts back what you had.")
  b.edit:SetText(""); b.edit:SetFocus()
  b.go:SetText("Import")
  b.go:SetScript("OnClick", function()
    local ok, why = Y.ImportCode(b.edit:GetText())
    if ok then b:Hide() else C.Print("|cffff8040Kina sync:|r " .. tostring(why)) end
  end)
  b:Show()
end

------------------------------------------------------------------ status, for /kina sync
function Y.Status()
  local lines = {}
  local o = type(KinaSyncOut) == "table" and KinaSyncOut or nil
  lines[#lines + 1] = "this PC: " .. Y.PC() .. (o and o.seq and ("  (copy " .. o.seq .. ")") or "")
  if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Kina_Sync")) and not (IsAddOnLoaded and IsAddOnLoaded("Kina_Sync")) then
    lines[#lines + 1] = "|cffff8040the Kina_Sync folder isn't loaded|r: it comes in Kina's download; without it only /kina export and import work"
  end
  local others = 0
  for pc, x in pairs(type(KinaSyncIn) == "table" and KinaSyncIn or {}) do
    if pc ~= Y.PC() and type(x) == "table" then
      others = others + 1
      local snap = type(x.realms) == "table" and x.realms[realm()]
      lines[#lines + 1] = string.format("other PC %s: %s", tostring(pc),
        snap and ("copy " .. tostring(snap.seq) .. ", saved " .. ((C.Board and C.Board.Ago and C.Board.Ago(snap.t)) or tostring(snap.t))) or "nothing for this realm")
    end
  end
  if others == 0 then lines[#lines + 1] = "no other PC's copy here yet (the Kina Sync program brings it; or use /kina export and /kina import)" end
  return lines
end

------------------------------------------------------------------ wiring
do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN"); f:RegisterEvent("PLAYER_LOGOUT")
  f:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_LOGIN" then
      -- after the realm profile is settled
      if C.After then C.After(3, function() pcall(Y.ReadIn) end) else pcall(Y.ReadIn) end
    elseif ev == "PLAYER_LOGOUT" then
      pcall(Y.WriteOut)
    end
  end)
end
