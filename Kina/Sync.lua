-- Kina















local _, C = ...
local Y = {}
C.Sync = Y
Y.VERSION = 1
Y.MAX_RENOWN = 10000000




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


local function hash(s) return (C.SyncCore and C.SyncCore.Hash and C.SyncCore.Hash(s)) or "0" end
local function realm() return (C.db and C.db.profileRealm) or (C.Realm and C.Realm()) or "?" end
local function copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = copy(v) end
  return o
end
Y.Copy = copy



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


function Y.Snapshot(withLoot)
  local text = Y.Ser(Y.Collect(withLoot))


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



function Y.Acks()
  local E = C.SyncAll
  local a = {}
  if not E then return a end
  local x = E.State(C.db)
  for pc, p in pairs(x.peers) do if type(p) == "table" and tonumber(p.t) then a[pc] = p.t end end
  return a
end


function Y.Since()
  local mypc, r = Y.PC(), realm()
  local since, any = nil, false
  local cut = ((C.Now and C.Now()) or 0) - 30 * 86400
  for pc, o in pairs(type(KinaSyncIn) == "table" and KinaSyncIn or {}) do
    local snap = pc ~= mypc and type(o) == "table" and type(o.realms2) == "table" and o.realms2[r]
    if type(snap) == "table" and (tonumber(snap.t) or 0) > cut then
      any = true
      local a = type(snap.ack) == "table" and tonumber(snap.ack[mypc]) or 0
      since = since and math.min(since, a) or a
    end
  end
  if not any then return 0 end
  return since or 0
end
function Y.WriteOut()
  if not C.db then return end
  local o = out()
  o.seq = (tonumber(o.seq) or 0) + 1
  local snap = Y.Snapshot(true)
  snap.seq = o.seq
  o.realms[snap.realm] = snap
  o.v = Y.VERSION
  local E = C.SyncAll
  if E then
    local ok, pay = pcall(E.Collect, C.db, Y.Since())
    if ok and pay then
      o.realms2 = type(o.realms2) == "table" and o.realms2 or {}
      o.realms2[snap.realm] = { v = E.VERSION, pc = Y.PC(), realm = snap.realm, t = snap.t, build = C.BUILD, seq = o.seq,
        data = pay.data, st = pay.st, del = pay.del, n = pay.n, sum = pay.sum, since = pay.since, mixed = pay.mixed, ack = Y.Acks() }
    elseif C.LogError then C.LogError("sync collect", pay) end
  end
  return snap
end




Y.reloading = false
if hooksecurefunc then
  pcall(hooksecurefunc, "ReloadUI", function() Y.reloading = true end)
  if type(C_UI) == "table" and C_UI.Reload then pcall(hooksecurefunc, C_UI, "Reload", function() Y.reloading = true end) end
end
function Y.Slim()
  if type(KinaSyncOut) ~= "table" then return false end
  local o, r = KinaSyncOut, realm()
  if type(o.realms) == "table" then o.realms[r] = nil end
  if type(o.realms2) == "table" then o.realms2[r] = nil end
  o.slimAt = (C.Now and C.Now()) or 0
  return true
end
function Y.Installed() return type(KinaSyncOut) == "table" or (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Kina_Sync")) or false end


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



function Y.JoinStreak(mine, ks)
  if type(ks) ~= "table" or not (tonumber(ks.last) or tonumber(ks.seen)) then return mine, false end
  local P = C.Progress
  local seenOf = P and P.StreakSeen or function(k) return tonumber(k.seen) or 0 end
  local function cp(k) return { days = num(k.days), half = k.half and true or false, halfRun = num(k.halfRun), last = num(k.last), seen = seenOf(k) } end
  local a = cp(ks)
  if type(mine) ~= "table" or not (tonumber(mine.last) or tonumber(mine.seen)) then return a, true end
  local m = cp(mine)
  local old, new = m, a
  if num(a.seen) <= num(m.seen) then old, new = a, m end
  local best = new
  local startDay = num(new.last) - math.max(1, num(new.days)) + 1
  local away = startDay * 86400 + ((C.DayOffset) or 0) - num(old.seen)
  if num(old.seen) > 0 and away <= 48 * 3600 then
    local overlap = (startDay <= num(old.last)) and (num(old.last) - startDay + 1) or 0
    local j = cp(new)
    j.days = math.max(num(new.days), num(old.days) + num(new.days) - overlap)
    if away > 24 * 3600 and num(new.days) < 2 then j.half, j.halfRun = true, num(new.days) end
    if j.days > num(new.days) then best = j end
  end
  if best.days ~= m.days or best.seen ~= m.seen or best.half ~= m.half then return best, true end
  return mine, false
end

local SECTION = { farmHist = "farmHist", keep = "keep", vouch = "vouch", feedback = "fb", trades = "trades" }
function Y.MergeSection(section, tv)
  local key = SECTION[section]
  if not key then return 0 end
  local sum = Y.Merge({ [key] = tv }, { [key] = true })
  return (sum.farms or 0) + (sum.keep or 0) + (sum.commends or 0) + (sum.feedback or 0) + (sum.trades or 0)
end
function Y.CollectFeedback()
  local data = Y.Collect(false)
  return data.fb
end

function Y.CollectTrades(since)
  local d = C.db
  local cut = math.max((tonumber(since) or 0) - 3 * 86400, ((C.Now and C.Now()) or 0) - 45 * 86400)
  local out = {}
  for _, e in ipairs(type(d.ledger) == "table" and type(d.ledger.trades) == "table" and d.ledger.trades or {}) do
    if type(e) == "table" and not e.pc and (tonumber(e.t) or 0) >= cut then
      local c = {}
      for k, v in pairs(e) do
        local tv = type(v)
        if tv == "string" or tv == "number" or tv == "boolean" then c[k] = v
        elseif tv == "table" and k == "used" then c.used = copy(v) end
      end
      out[#out + 1] = c
    end
  end
  return out
end



function Y.Merge(data, parts)
  local d = C.db
  local sum = { renownFrom = nil, renownTo = nil, farms = 0, kills = 0, mobs = 0, commends = 0, keep = 0, streak = false }
  if type(data) ~= "table" then return sum end
  local function want(k) return not parts or parts[k] end
  if not parts then

    d.syncUndo = { t = (C.Now and C.Now()) or 0, realm = realm(), prog = copy(d.prog), streak = copy(d.streak), farmHist = copy(d.farmHist),
      keep = copy(d.keep), vgiven = copy(d.vouch and d.vouch.given), vclosed = copy(d.vouch and d.vouch.closed), loot = {} }
  end


  if not parts and C.SyncAll and (type(data.prog) == "table" or type(data.loot) == "table") then
    local x = C.SyncAll.State(d)
    local before = d.prog and d.prog[C.Season and C.Season.id or "S1"] and tonumber(d.prog[C.Season and C.Season.id or "S1"].renown)
    local s2 = C.SyncAll.Merge(d, { pc = "legacy", data = { prog = data.prog, loot = data.loot } }, { legacy = true })
    if s2 then
      d.syncUndo.j = C.SyncAll.SaveJournal(s2.journal)
      sum.mobs = s2.counts
      local cur = d.prog and d.prog[C.Season and C.Season.id or "S1"]
      if cur and before and tonumber(cur.renown) and cur.renown > before then sum.renownFrom, sum.renownTo = before, cur.renown end
    end
  end
  d.prog = type(d.prog) == "table" and d.prog or {}



  local ks, mine = data.streak, d.streak
  if want("streak") and type(ks) == "table" and (tonumber(ks.last) or tonumber(ks.seen)) then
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

  d.farmHist = type(d.farmHist) == "table" and d.farmHist or {}
  for k, e in pairs(want("farmHist") and type(data.farmHist) == "table" and data.farmHist or {}) do
    if type(e) == "table" and d.farmHist[k] == nil then d.farmHist[k] = copy(e); sum.farms = sum.farms + 1 end
  end
  d.keep = type(d.keep) == "table" and d.keep or {}
  for id, v in pairs(want("keep") and type(data.keep) == "table" and data.keep or {}) do
    if v and d.keep[id] == nil then d.keep[id] = v; sum.keep = sum.keep + 1 end
  end
  local vg = want("vouch") and type(data.vouch) == "table" and data.vouch or {}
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


  if want("fb") and type(data.fb) == "table" then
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

              loc.msgs[#loc.msgs + 1] = { mine = m.mine, t = m.t, text = m.text, got = m.got or nil, sent = true, fromSync = true, seq = m.seq }
              added = true
              sum.feedback = (sum.feedback or 0) + 1
            end
          end
        end
        if added then table.sort(loc.msgs, function(a, b) return (tonumber(a.t) or 0) < (tonumber(b.t) or 0) end) end


        local rt, lt = tonumber(th.doneT), tonumber(loc.doneT)
        if rt and (not lt or rt > lt) then loc.done = th.done and true or nil; loc.doneT = rt
        elseif not rt and th.done and not lt then loc.done = true end

        loc.got = type(loc.got) == "table" and loc.got or {}
        for mk, v in pairs(type(th.gotMarks) == "table" and th.gotMarks or {}) do if v then loc.got[mk] = true end end
      end
    end
  end


  if want("trades") and type(data.trades) == "table" and #data.trades > 0 then
    d.ledger = type(d.ledger) == "table" and d.ledger or {}
    d.ledger.trades = type(d.ledger.trades) == "table" and d.ledger.trades or {}
    local list = d.ledger.trades

    local function key(e) if e.mk then return "mk|" .. tostring(e.mk) end return tostring(e.kind) .. "|" .. tostring(e.id) .. "|" .. tostring(math.floor(tonumber(e.t) or 0)) .. "|" .. tostring(e.qty) .. "|" .. tostring(e.total) end
    local have = {}
    for _, e in ipairs(list) do if type(e) == "table" then have[key(e)] = true end end
    local added = 0

    local function twin(e)
      if e.kind ~= "ahsale" or e.mk then return false end
      for i = #list, math.max(1, #list - 4000), -1 do
        local m = list[i]
        if m.kind == "ahsale" and not m.pc and m.id == e.id and m.qty == e.qty and m.gross == e.gross and m.cut == e.cut
            and m.deposit == e.deposit and (m.total or 0) == (e.total or 0) and math.abs((tonumber(m.t) or 0) - (tonumber(e.t) or 0)) <= 12 * 3600 then
          return true
        end
      end
      return false
    end
    for _, e in ipairs(data.trades) do
      if type(e) == "table" and type(e.kind) == "string" and tonumber(e.t) and not have[key(e)] and not twin(e) then
        local c = copy(e); c.pc = true
        list[#list + 1] = c; have[key(e)] = true; added = added + 1
      end
    end
    if added > 0 then
      table.sort(list, function(a, b) return (tonumber(a.t) or 0) < (tonumber(b.t) or 0) end)
      if C.FixDoubleMail then pcall(C.FixDoubleMail) end
      if C.TrimTrades then C.TrimTrades(list) else while #list > (C.LEDGER_MAX or 25000) do table.remove(list, 1) end end
      if C.Batches and C.Batches.Forget then C.Batches.Forget() end
      sum.trades = added
    end
  end


  d.loot = type(d.loot) == "table" and d.loot or {}
  for npc, r in pairs({}) do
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
  if u.v2 and C.SyncAll then

    for i = #(u.js or {}), 1, -1 do C.SyncAll.ApplyUndo(d, u.js[i]) end
    d.syncUndo = nil
    if C.Batches and C.Batches.Forget then pcall(C.Batches.Forget) end
    if C.Share and C.Share.InvalidateMarket then pcall(C.Share.InvalidateMarket) end
    C.Print("Kina sync: put back what you had before the last merge.")
    if C.Log then pcall(C.Log, "sync", "undo") end
    return true
  end
  if u.j and C.SyncAll then C.SyncAll.ApplyUndo(d, u.j) end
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


function Y.Check2(snap)
  local E = C.SyncAll
  if not E then return false, "this Kina can't read it" end
  if (tonumber(snap.v) or 0) > E.VERSION then return false, "made by a newer Kina: update this one" end
  if type(snap.pc) ~= "string" or type(snap.data) ~= "table" then return false, "it's damaged" end
  return true
end
local function say2(sum, from)
  local bits = {}
  if (sum.counts or 0) > 0 then bits[#bits + 1] = sum.counts .. " counts added" end
  if (sum.records or 0) > 0 then bits[#bits + 1] = sum.records .. " records" end
  if (sum.settings or 0) > 0 then bits[#bits + 1] = sum.settings .. " settings" end
  if #bits == 0 then return false end
  C.Print("|cffffc54aKina sync:|r " .. from .. ": " .. table.concat(bits, ", ") .. ". (/kina sync undo puts it back)")
  return true
end
function Y.ReadIn()
  if not C.db or type(KinaSyncIn) ~= "table" then return 0 end
  local mypc, r, taken = Y.PC(), realm(), 0
  local s = seen()
  local undo = nil
  for pc, o in pairs(KinaSyncIn) do
    local snap2 = type(o) == "table" and type(o.realms2) == "table" and o.realms2[r]
    local snap = type(o) == "table" and type(o.realms) == "table" and o.realms[r]
    if pc ~= mypc and type(snap2) == "table" and C.SyncAll then

      local key = tostring(pc) .. "|" .. r
      local seq = tonumber(snap2.seq) or 0
      if seq > (tonumber(s[key]) or 0) then
        local ok, why = Y.Check2(snap2)
        if ok then
          local sum, err = C.SyncAll.Merge(C.db, snap2)
          if sum then
            s[key] = seq
            taken = taken + 1
            undo = undo or { v2 = true, t = (C.Now and C.Now()) or 0, realm = r, js = {} }
            undo.js[#undo.js + 1] = C.SyncAll.SaveJournal(sum.journal)
            say2(sum, "from your other PC")
            if C.Log then pcall(C.Log, "sync", "in2", pc, seq) end

            snap2.data, snap2.st, snap2.del = nil, nil, nil
            if type(o.realms) == "table" then o.realms[r] = nil end
          else
            C.Print("|cffff8040Kina sync:|r couldn't take your other PC's copy (nothing was changed): " .. tostring(err))
          end
        else
          s[key] = seq
          C.Print("|cffff8040Kina sync:|r skipped your other PC's copy: " .. tostring(why) .. ".")
        end
      end
    elseif pc ~= mypc and type(snap) == "table" then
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
          s[key] = seq
          C.Print("|cffff8040Kina sync:|r skipped your other PC's copy: " .. tostring(why) .. ".")
        end
      end
    end
  end
  if undo then C.db.syncUndo = undo end
  if taken > 0 then
    if C.Share and C.Share.InvalidateMarket then pcall(C.Share.InvalidateMarket) end
    if C.Batches and C.Batches.Forget then pcall(C.Batches.Forget) end
    pcall(Y.WriteOut)
    if C.Board and C.Board.SendMine and C.After then C.After(15, function() pcall(C.Board.SendMine) end) end
  end
  return taken
end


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


local box
local function makeBox()
  if box then return box end
  box = CreateFrame("Frame", "KinaSyncBox", UIParent, "BasicFrameTemplateWithInset")
  box:SetSize(520, 300); box:SetPoint("CENTER"); box:SetFrameStrata("DIALOG"); box:EnableMouse(true)
  if box.TitleText then box.TitleText:SetText("Kina sync") end
  box.note = C.Text(box, "OVERLAY", "GameFontHighlight")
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


do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN"); f:RegisterEvent("PLAYER_LOGOUT")
  f:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_LOGIN" then

      if C.After then C.After(3, function() pcall(Y.ReadIn) end) else pcall(Y.ReadIn) end
    elseif ev == "PLAYER_LOGOUT" then
      if Y.reloading then pcall(Y.Slim) else pcall(Y.WriteOut) end
    end
  end)
end
