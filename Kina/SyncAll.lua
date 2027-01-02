-- Kina























local _, C = ...
local E = {}
C.SyncAll = E
E.VERSION = 2
E.FULL_DAYS = 30

local SEP = "\031"
local NIL = {}


local function num(v) return tonumber(v) or 0 end
local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end
E.Copy = copy
local function seg(k) return (type(k) == "number" and "#" or "$") .. tostring(k) end
local function now() return (C.Now and C.Now()) or (time and time()) or 0 end


local function newNode() return { lit = {} } end
local ROOT = newNode()
E.TOP = {}
local function rule(pat, kind, opt)
  local r = opt or {}
  r.k = kind
  local node = ROOT
  local first = true
  for p in pat:gmatch("[^%.]+") do
    if first then E.TOP[p] = E.TOP[p] or kind; first = false end
    if p == "**" then node.deep = r; return r end
    local nxt
    if p == "*" then node.star = node.star or newNode(); nxt = node.star
    else node.lit[p] = node.lit[p] or newNode(); nxt = node.lit[p] end
    node = nxt
  end
  node.rule = r
  return r
end
E.Rule = rule
local LEAF = { count = true, max = true, min = true, ["or"] = true, newest = true, keep = true }

local function resolve(node, inh, k)
  local nxt = node and (node.lit[tostring(k)] or node.star)
  local inhChild = (node and node.deep) or inh
  local r = (nxt and nxt.rule) or inhChild
  return r, nxt, (nxt and nxt.deep) or inhChild
end
E.Resolve = function(path)
  local node, inh, r = ROOT, nil, nil
  for p in path:gmatch("[^%.]+") do
    local key = tonumber(p) or p
    r, node, inh = resolve(node, inh, key)
  end
  return r
end


local function recTime(v, f)
  if type(v) ~= "table" then return 0 end
  if type(f) == "table" then for _, x in ipairs(f) do if tonumber(v[x]) then return num(v[x]) end end; return 0 end
  return num(v[f or "t"])
end


function E.State(d)
  d = d or C.db
  local x = d.syncX
  if type(x) ~= "table" then
    x = { recv = {}, peers = {}, base = {}, stamp = {}, made = now() }


    x.mixed = (type(d.syncSeen) == "table" and next(d.syncSeen) ~= nil) or (type(d.syncUndo) == "table") or false
    d.syncX = x
  end
  for _, k in ipairs({ "recv", "peers", "base", "stamp", "oLast", "oAcc" }) do if type(x[k]) ~= "table" then x[k] = {} end end
  return x
end


local J
local stack = {}
local function jdb(k, old)
  if not J then return end
  local keys = {}
  for i = 1, #stack do keys[i] = stack[i] end
  keys[#keys + 1] = k
  J.db[#J.db + 1] = { keys, copy(old), old == nil or nil }
end
local function jmap(map, key, old)
  if not J then return end
  J.map[#J.map + 1] = { map, key, old, old == nil or nil }
end
local function set(t, k, v)
  jdb(k, t[k])
  t[k] = v
end



local function stampWalk(x, mine, node, inh, path, depth, init)
  for k, v in pairs(mine) do
    local r, nxt, inhC = resolve(node, inh, k)
    if r or depth > 0 or nxt then
      local p = path .. SEP .. seg(k)
      if type(v) == "table" then
        if (not r) or LEAF[r.k] then stampWalk(x, v, nxt, inhC, p, depth + 1, init) end
      elseif r and r.k == "newest" then
        local b = x.base[p]
        if b == nil and init then x.base[p] = v
        elseif b ~= v then x.base[p] = v; x.stamp[p] = now() end
      end
    end
  end
end

local function keysOf(p)
  local out = {}
  for sg in (p .. SEP):gmatch("(.-)" .. SEP) do
    if sg ~= "" then
      local t, v = sg:sub(1, 1), sg:sub(2)
      out[#out + 1] = (t == "#") and tonumber(v) or v
    end
  end
  return out
end
E.KeysOf = keysOf
local function getAt(d, keys)
  local t = d
  for i = 1, #keys do if type(t) ~= "table" then return nil end; t = t[keys[i]] end
  return t
end
local GONE = "\0nil"

local function stampDeletes(d, x)
  for p, b in pairs(x.base) do
    if b ~= GONE and getAt(d, keysOf(p)) == nil then x.base[p] = GONE; x.stamp[p] = now() end
  end
end
function E.ApplyDeletes(d, x, del, sum)
  for p, t in pairs(del) do
    if tonumber(t) and t == t and t > num(x.stamp[p]) then
      if t > now() + 86400 then t = now() end
      local keys = keysOf(p)
      local r = E.Resolve and (function()
        local node, inh, rr = ROOT, nil, nil
        for _, kk in ipairs(keys) do rr, node, inh = resolve(node, inh, kk) end
        return rr
      end)()
      if r and r.k == "newest" then
        local parent = getAt(d, { unpack(keys, 1, #keys - 1) })
        local last = keys[#keys]
        if type(parent) == "table" and parent[last] ~= nil then
          stack = {}
          for i = 1, #keys - 1 do stack[i] = keys[i] end
          set(parent, last, nil)
          stack = {}
          sum.settings = sum.settings + 1
        end
        jmap("base", p, x.base[p]); x.base[p] = GONE
        jmap("stamp", p, x.stamp[p]); x.stamp[p] = t
      end
    end
  end
end
function E.Deletes(d)
  local x = E.State(d)
  local out = {}
  for p, b in pairs(x.base) do if b == GONE and x.stamp[p] then out[p] = x.stamp[p] end end
  return out
end
function E.Stamp(d)
  d = d or C.db
  local x = E.State(d)
  local init = not x.stamped
  for top in pairs(E.NEWEST_TOP) do
    local v = d[top]
    local r, nxt, inhC = resolve(ROOT, nil, top)
    if type(v) == "table" then stampWalk(x, v, nxt, inhC, SEP .. seg(top), 1, init)
    elseif v ~= nil and r and r.k == "newest" then
      local p = SEP .. seg(top)
      local b = x.base[p]
      if b == nil and init then x.base[p] = v elseif b ~= v then x.base[p] = v; x.stamp[p] = now() end
    end
  end
  if not init then stampDeletes(d, x) end
  x.stamped = true
end


local function collectWalk(x, ctx, mine, node, inh, path, depth)
  local out = {}
  for k, v in pairs(mine) do
    local r, nxt, inhC = resolve(node, inh, k)
    if depth == 0 and not r and not nxt then r = { k = "skip" } end
    local p = path .. SEP .. seg(k)
    local kind = r and r.k or "keep"
    if kind == "skip" then

    elseif kind == "count" and type(v) == "number" then
      local rc = num(x.recv[p])
      if rc > v then rc = v; x.recv[p] = (v > 0) and v or nil end
      local cur = v - rc



      local last, acc = x.oLast[p], x.oAcc[p]
      if last == nil or acc == nil then acc = cur
      elseif cur > last then acc = acc + (cur - last) end
      x.oLast[p], x.oAcc[p] = cur, acc
      ctx.visited[p] = true

      out[k] = acc
      if acc > 0 then ctx.n = ctx.n + 1; ctx.sum = ctx.sum + acc end
    elseif kind == "fn" and r.collect then
      local o = r.collect(v, ctx, mine, k)
      if o ~= nil then out[k] = o end
    elseif kind == "list" or kind == "rec" or kind == "fn" then
      if r.since and type(v) == "table" then

        local o = {}
        for kk, e in pairs(v) do if r.since(e, ctx.since, kk) then o[kk] = e end end
        out[k] = o
      else out[k] = v end
    elseif type(v) == "table" then


      if not nxt and LEAF[kind] and kind ~= "count" then out[k] = v
      else out[k] = collectWalk(x, ctx, v, nxt, inhC, p, depth + 1) end
    else
      out[k] = v
    end
  end
  return out
end

function E.Collect(d, since)
  d = d or C.db
  local x = E.State(d)
  pcall(E.Stamp, d)
  local ctx = { since = since or 0, n = 0, sum = 0, visited = {} }
  local data = collectWalk(x, ctx, d, ROOT, nil, "", 0)

  for p in pairs(x.oLast) do if not ctx.visited[p] then x.oLast[p] = 0 end end
  for p in pairs(x.recv) do if not ctx.visited[p] then x.recv[p] = nil end end

  local st = {}
  for p, t in pairs(x.stamp) do if x.base[p] ~= GONE then st[p] = t end end
  return { data = data, st = st, del = E.Deletes(d), n = ctx.n, sum = ctx.sum % 2147483647, since = ctx.since, mixed = x.mixed and true or false }
end


local function mergeWalk(x, ctx, mine, theirs, node, inh, path, depth)
  for k, tv in pairs(theirs) do
    local r, nxt, inhC = resolve(node, inh, k)
    if depth == 0 and not r and not nxt then r = { k = "skip" } end
    local kind = r and r.k or "keep"
    local p = path .. SEP .. seg(k)
    local mv = mine[k]
    if kind == "skip" then

    elseif kind == "count" and type(tv) == "number" then
      if (mv == nil or type(mv) == "number") and tv >= 0 and not (r.limit and tv > r.limit) then
        local seen = ctx.peer.seen[p]
        local delta
        if ctx.first then delta = math.max(0, tv - num(mv))
        else delta = tv - num(seen); if delta < 0 then delta = 0 end end
        if seen ~= tv then jmap("seen", p, seen); ctx.peer.seen[p] = tv end
        if mv == nil and delta == 0 then set(mine, k, 0) end
        if delta > 0 and tv == tv and delta < 1e12 then
          set(mine, k, num(mv) + delta)
          jmap("recv", p, x.recv[p]); x.recv[p] = num(x.recv[p]) + delta
          ctx.sum.counts = ctx.sum.counts + 1
        end
      end
    elseif type(tv) == "table" and (kind == "count" or (LEAF[kind] and kind ~= "keep" and kind ~= "newest")) then
      if mv == nil then mv = {}; set(mine, k, mv) end
      if type(mv) == "table" then
        stack[#stack + 1] = k
        mergeWalk(x, ctx, mv, tv, nxt, inhC, p, depth + 1)
        stack[#stack] = nil
      end
    elseif kind == "max" then
      if tonumber(tv) and (mv == nil or (tonumber(mv) and tv > mv)) then set(mine, k, tv) end
    elseif kind == "min" then
      if tonumber(tv) and (mv == nil or (tonumber(mv) and tv < mv)) then set(mine, k, tv) end
    elseif kind == "or" then
      if tv and not mv then set(mine, k, tv) end
    elseif kind == "newest" then
      if type(tv) == "table" then
        if mv == nil then mv = {}; set(mine, k, mv) end
        if type(mv) == "table" then
          stack[#stack + 1] = k
          mergeWalk(x, ctx, mv, tv, nxt, inhC, p, depth + 1)
          stack[#stack] = nil
        end
      else
        local ts, ms = tonumber(ctx.st[p]), tonumber(x.stamp[p])

        if ts and (ts ~= ts or ts > now() + 86400) then ts = now() end



        local tie = ts and ms and ts == ms and mv ~= tv and (mv == nil or tostring(tv) > tostring(mv))
        if (ts and ts > (ms or 0) and mv ~= tv) or tie or (mv == nil and ms == nil) then
          set(mine, k, tv)
          jmap("base", p, x.base[p]); x.base[p] = tv
          if ts then jmap("stamp", p, x.stamp[p]); x.stamp[p] = ts end
          ctx.sum.settings = ctx.sum.settings + 1
        end
      end
    elseif kind == "rec" then
      if type(tv) == "table" and (type(mv) ~= "table" or recTime(tv, r.f) > recTime(mv, r.f)) then
        set(mine, k, copy(tv)); ctx.sum.records = ctx.sum.records + 1
      end
    elseif kind == "list" then
      if type(tv) == "table" then
        if type(mv) ~= "table" then mv = {}; set(mine, k, mv) end
        local added = E.MergeList(mv, tv, r, k)
        ctx.sum.records = ctx.sum.records + added
      end
    elseif kind == "fn" then
      if r.merge then
        ctx.tparent = theirs
        local ok, n = pcall(r.merge, mine, k, tv, ctx)
        if ok then ctx.sum.records = ctx.sum.records + (tonumber(n) or 0)
        elseif C.LogError then C.LogError("sync " .. tostring(k), n) end
      end
    else
      if mv == nil and nxt and type(tv) == "table" then

        mv = {}; set(mine, k, mv)
        stack[#stack + 1] = k
        mergeWalk(x, ctx, mv, tv, nxt, inhC, p, depth + 1)
        stack[#stack] = nil
        ctx.sum.records = ctx.sum.records + 1
      elseif mv == nil then
        set(mine, k, copy(tv)); ctx.sum.records = ctx.sum.records + 1
      elseif type(mv) == "table" and type(tv) == "table" then
        stack[#stack + 1] = k
        mergeWalk(x, ctx, mv, tv, nxt, inhC, p, depth + 1)
        stack[#stack] = nil
      end
    end
  end
end



function E.MergeList(mine, theirs, r, name)
  local keyOf = r.key or function(e) return tostring(e) end
  local isArr = (#mine > 0 or #theirs > 0) and not r.keyed
  local have = {}
  if isArr then
    for i, e in ipairs(mine) do local ok, kk = pcall(keyOf, e); if ok and kk then have[kk] = i end end
  end
  local added, old = 0, nil
  local function snap() if not old then old = copy(mine) end end
  if isArr then
    for _, e in ipairs(theirs) do
      local ok, kk = pcall(keyOf, e)
      if ok and kk ~= nil then
        local i = have[kk]
        if not i then
          snap(); mine[#mine + 1] = copy(e); have[kk] = #mine; added = added + 1
        elseif r.newer and r.newer(e, mine[i]) then
          snap(); mine[i] = copy(e); added = added + 1
        end
      end
    end
    if added > 0 then
      if r.sort then table.sort(mine, r.sort) end
      if r.cap then while #mine > r.cap do table.remove(mine) end end
    end
  else
    for kk, e in pairs(theirs) do
      local m = mine[kk]
      if m == nil then snap(); mine[kk] = copy(e); added = added + 1
      elseif r.newer and r.newer(e, m) then snap(); mine[kk] = copy(e); added = added + 1 end
    end
  end
  if old then

    local keys = {}
    for i = 1, #stack do keys[i] = stack[i] end
    keys[#keys + 1] = name
    if J then J.db[#J.db + 1] = { keys, old } end
  end
  return added
end


function E.Merge(d, snap, opts)
  d = d or C.db
  opts = opts or {}
  local x = E.State(d)
  pcall(E.Stamp, d)
  local pc = tostring(snap.pc or "?")
  local peer = x.peers[pc]
  local first = opts.legacy or not peer
  if not peer then peer = { seen = {} } end
  if type(peer.seen) ~= "table" then peer.seen = {} end


  local sq = tonumber(snap.seq)
  if not opts.legacy and sq and tonumber(peer.seq) and sq <= peer.seq then
    return { counts = 0, records = 0, settings = 0, stale = true, journal = { db = {}, map = {}, pc = pc } }
  end

  if not opts.legacy and not peer.t and not (snap.mixed or x.mixed) then first = false end
  local sum = { counts = 0, records = 0, settings = 0 }
  local ctx = { peer = peer, first = first, st = type(snap.st) == "table" and snap.st or {}, sum = sum, d = d, legacy = opts.legacy }

  ctx.mineCharT, ctx.charT = {}, {}
  local data = type(snap.data) == "table" and snap.data or {}
  for key, c in pairs(type(d.chars) == "table" and d.chars or {}) do if type(c) == "table" and type(c.nw) == "table" then ctx.mineCharT[key] = num(c.nw.t) end end
  for key, c in pairs(type(data.chars) == "table" and data.chars or {}) do if type(c) == "table" and type(c.nw) == "table" then ctx.charT[key] = num(c.nw.t) end end
  J = opts.journal or { db = {}, map = {}, t = now(), pc = pc }
  J.pc = pc
  if not opts.legacy then J.peerNew = (x.peers[pc] == nil) or nil; J.peerT = x.peers[pc] and x.peers[pc].t; J.peerSeq = x.peers[pc] and x.peers[pc].seq end
  stack = {}
  local ok, err = pcall(mergeWalk, x, ctx, d, data, ROOT, nil, "", 0)
  if ok and type(snap.del) == "table" then ok, err = pcall(E.ApplyDeletes, d, x, snap.del, sum) end
  local jr = J
  J = nil
  if not opts.legacy then
    peer.t = math.max(num(peer.t), num(snap.t))
    if sq then peer.seq = math.max(num(peer.seq), sq) end
    x.peers[pc] = peer
  end
  if not ok then

    E.ApplyUndo(d, jr)
    if C.LogError then C.LogError("sync merge", err) end
    return nil, err
  end
  sum.journal = jr
  return sum
end


function E.ApplyUndo(d, j)
  d = d or C.db
  if type(j) ~= "table" then return false end
  local x = E.State(d)

  local db = type(j.db) == "table" and j.db or {}
  for i = #db, 1, -1 do
    local e = db[i]
    local keys, old = e[1], e[2]
    if e[3] then old = NIL end
    local t = d
    for n = 1, #keys - 1 do
      local nx = t[keys[n]]
      if type(nx) ~= "table" then nx = {}; t[keys[n]] = nx end
      t = nx
    end
    if old == NIL then t[keys[#keys]] = nil else t[keys[#keys]] = copy(old) end
  end
  local mp = type(j.map) == "table" and j.map or {}
  for i = #mp, 1, -1 do
    local m, key, old = mp[i][1], mp[i][2], mp[i][3]
    if mp[i][4] then old = NIL end
    local tgt = (m == "seen") and (x.peers[j.pc] and x.peers[j.pc].seen) or x[m]
    if type(tgt) == "table" then
      if old == NIL then tgt[key] = nil else tgt[key] = old end
    end
  end
  if j.peerNew then x.peers[j.pc] = nil
  elseif x.peers[j.pc] then x.peers[j.pc].t = j.peerT; x.peers[j.pc].seq = j.peerSeq end
  return true
end

function E.SaveJournal(j) return type(j) == "table" and j or nil end


local function list(pat, key, opt) opt = opt or {}; opt.key = key; return rule(pat, "list", opt) end
local function keyOf(...)
  local f = { ... }
  return function(e)
    if type(e) ~= "table" then return tostring(e) end
    local b = {}
    for i, n in ipairs(f) do
      local v = e[n]
      if type(v) == "number" then v = math.floor(v * 1000 + 0.5) / 1000 end
      b[i] = tostring(v)
    end
    return table.concat(b, "|")
  end
end
local function newerBy(f) return function(a, b) return recTime(a, f) > recTime(b, f) end end
local DAY = 86400


for _, f in ipairs({ "kills", "looted", "coin", "coinLoots", "pp", "ppCoin", "skins" }) do rule("loot.*." .. f, "count") end
for _, f in ipairs({ "items", "ppItems", "skinItems" }) do rule("loot.*." .. f .. ".*", "count") end
list("loot.*.locs", keyOf("m", "x", "y"), { newer = function(a, b) return num(a.n) > num(b.n) end })
rule("loot.**", "keep")

rule("hotSeen.*.hk", "count")
rule("hotSeen.*.first", "min")
rule("hotSeen.*.frozenG", "max")
rule("hotSeen.**", "keep")

for _, f in ipairs({ "renown", "xp", "hours", "gold" }) do rule("prog.*." .. f, "count", { limit = 1e9 }) end
rule("prog.*.kills.*", "count")
rule("prog.*.best.*", "max")
rule("prog.**", "keep")

rule("chars.*.plateKills", "count")
rule("chars.*.level", "max")
rule("chars.*.prof.*", "max")
rule("chars.*.knownProf.*", "max")
rule("chars.*.known.*", "or")
rule("chars.*.fp.*", "or")
rule("chars.*.nw", "rec", { f = "t" })
rule("chars.*.bank", "fn", {

  merge = function(parent, k, tv, ctx)
    local key = stack[#stack]
    local mineT = ctx.mineCharT and ctx.mineCharT[key] or 0
    local theirT = ctx.charT and ctx.charT[key] or 0
    if type(tv) == "table" and (parent[k] == nil or theirT > mineT) then set(parent, k, copy(tv)); return 1 end
    return 0
  end,
})
rule("chars.**", "keep")
rule("meFull.*", "keep"); rule("surnames.*", "keep"); rule("mailAs.*", "keep")
rule("ahHeld.*", "rec", { f = "t" })

rule("pets.owned.*", "min")
rule("pets.bestBy.*", "max")
rule("pets.shownName", "newest"); rule("pets.shownNpc", "newest")
rule("pets.**", "keep")
rule("milestones.*.lv", "max")
rule("milestones.**", "keep")

rule("settings.pos", "skip"); rule("settings.ahDock", "skip"); rule("settings.craftTimerPos", "skip")
rule("settings.launchTime", "skip"); rule("settings.hudShown", "skip")
rule("settings.**", "newest")
rule("gather.**", "newest")
rule("ring", "newest"); rule("skin", "newest"); rule("boardAs", "newest")
rule("depositRatio.**", "newest"); rule("opts.**", "newest")
rule("mark", "rec", { f = "t" })

rule("pace.*.k", "count"); rule("pace.*.s", "count"); rule("pace.*.t", "max")
rule("paceBy.*.k", "count"); rule("paceBy.*.s", "count")
rule("netPace.*", "rec", { f = "t" })
rule("pace2.*.k", "count"); rule("pace2.*.s", "count"); rule("pace2.*.t", "max")
rule("paceBy2.*.k", "count"); rule("paceBy2.*.s", "count")
rule("netPace2.*", "rec", { f = "t" })
list("real.*.f", keyOf("t"), { sort = function(a, b) return num(a.t) > num(b.t) end, cap = 20 })
rule("craftTimes.*", "rec", { f = "n" })
rule("deObs.*.n", "count"); rule("deObs.*.mats.*", "count"); rule("deObs.**", "keep")
rule("tradeStats.complete", "count"); rule("tradeStats.missed", "count"); rule("tradeStats.cancelled", "count")
rule("tradeStats.lastMissed", "max"); rule("tradeStats.msgs", "skip")

rule("pockets.haulChars.*.*", "count")
rule("pockets.loot.*.picks", "count"); rule("pockets.loot.*.v", "max")
rule("pockets.loot.*.money.count", "count"); rule("pockets.loot.*.money.total", "count")
rule("pockets.loot.*.money.min", "min"); rule("pockets.loot.*.money.max", "max"); rule("pockets.loot.*.money.seen", "max")
list("pockets.loot.*.items", keyOf("link"), { newer = function(a, b) return num(a.qty) > num(b.qty) end })
list("pockets.loot.*.locs", keyOf("m", "x", "y"), { newer = function(a, b) return num(a.n) > num(b.n) end })
rule("pockets.loot.**", "keep")
rule("pockets.myPicks", "count")
rule("pockets.opts.*", "newest")
rule("pockets.noPockets.*", "or")
rule("pockets.**", "skip")

rule("recipes.*.owners.*", "or")
rule("recipes.**", "keep")
rule("items", "skip")
rule("vendor.*", "keep"); rule("noVend.*", "keep"); rule("noDE.*", "or")
rule("nodes.*.n", "count"); rule("nodes.*.items.*", "count"); rule("nodes.*.gn", "count"); rule("nodes.*.got.*", "count"); rule("nodes.**", "keep")
rule("entrances.*", "keep"); rule("npcs.*", "keep"); rule("realms.*", "keep"); rule("stock.**", "keep")
rule("offers.*", "rec", { f = "t" })

rule("board.*", "rec", { f = "t" }); rule("boardLinks.*", "rec", { f = "t" })
rule("records.*", "rec", { f = { "at", "t" } })
list("crowd", nil, { keyed = true, newer = newerBy("heard"), since = function(e, since) return type(e) == "table" and num(e.heard) > since end })
rule("mentor.**", "keep")
list("settles", keyOf("t", "who"))
rule("payout.owed", "skip")
list("payout.floors", keyOf("id", "t"))
rule("posts.*", "keep")




rule("cooldowns.*.*", "rec", { f = "seen" })
rule("reals.rule", "keep")
rule("reals.trace", "skip")
rule("reals.chars.*", "fn", {
  merge = function(parent, k, tv)
    if type(tv) ~= "table" then return 0 end
    local mine = parent[k]
    if type(mine) ~= "table" then set(parent, k, copy(tv)); return 1 end
    local n = 0
    stack[#stack + 1] = k
    if tonumber(tv.q) and num(tv.qt) > num(mine.qt) then set(mine, "q", tv.q); set(mine, "qt", tv.qt); n = n + 1 end
    if type(tv.b) == "table" then
      if type(mine.b) ~= "table" then set(mine, "b", {}) end
      stack[#stack + 1] = "b"
      for boss, e in pairs(tv.b) do
        if type(e) == "table" and num(e.t) > num(type(mine.b[boss]) == "table" and mine.b[boss].t) then set(mine.b, boss, copy(e)); n = n + 1 end
      end
      stack[#stack] = nil
    end
    stack[#stack] = nil
    return n
  end,
})
list("scanLog", keyOf("t"), { sort = function(a, b) return num(a.t) > num(b.t) end, cap = 200 })

local function gotSince(e, since) return type(e) == "table" and num(e.got or e.t) > since end
for _, k in ipairs({ "netPrices", "netNeutral", "netItemPrices" }) do
  list(k, nil, { keyed = true, newer = newerBy({ "got", "t" }), since = gotSince })
end

for _, k in ipairs({ "activeSession", "parked", "share", "log", "errlog", "textLog", "blocked", "syncUndo", "syncSeen", "syncX",
  "crowdSent", "crowdSentT", "hotNudge", "seenMail", "grantOut", "forgive", "pair", "nodeLearn", "lastReplicate",
  "lastSnapshotSeen", "lastRealm", "profileRealm", "schema", "selftest", "dropped", "newestSeen", "received", "outbox",
  "cardsPruned", "twinSaleFix260", "usedFix260", "keyNoMoney", "craftCountFix2525", "craftCountFix2526", "saleCountFix2526", "singleSaleFix2534", "ledgerFix0110",
  "skinReset0140", "stockCleared20", "streakRebuilt", "streakLogins", "rescored206", "debtsRetired", "levelCarried",
  "bannerFilled", "transportSaid", "stockAlerted", "sparkleCVars", "keepCleared", "mirror" }) do
  rule(k, "skip")
end



local function streakMerge(parent, k, tv, ctx)
  if type(tv) ~= "table" or not C.Sync or not C.Sync.JoinStreak then return 0 end
  local best, changed = C.Sync.JoinStreak(parent[k], tv)
  if changed then set(parent, k, best); return 1 end
  return 0
end
rule("streak", "fn", { merge = streakMerge })
rule("prog.*.streak", "fn", { merge = streakMerge })

local function legacy(section)
  return function(parent, k, tv, ctx)
    if not C.Sync or not C.Sync.MergeSection then return 0 end
    local before = copy(parent[k])
    local n = C.Sync.MergeSection(section, tv)
    if (tonumber(n) or 0) > 0 then
      local keys = {}
      for i = 1, #stack do keys[i] = stack[i] end
      keys[#keys + 1] = k
      if J then J.db[#J.db + 1] = { keys, before, before == nil or nil } end
    end
    return n
  end
end
rule("farmHist", "fn", { merge = legacy("farmHist") })
rule("keep", "fn", { merge = legacy("keep") })
rule("vouch", "fn", { merge = legacy("vouch"), collect = function(v) return type(v) == "table" and { given = v.given, closed = v.closed } or nil end })
rule("feedback", "fn", { merge = legacy("feedback"), collect = function(v) return C.Sync and C.Sync.CollectFeedback and C.Sync.CollectFeedback() or nil end })

rule("ledger", "fn", {
  collect = function(v, ctx)
    if type(v) ~= "table" then return nil end
    local o = { seen = v.seen, seenN = v.seenN, entries = v.entries, look = v.look }
    o.trades = C.Sync and C.Sync.CollectTrades and C.Sync.CollectTrades(ctx.since) or nil
    return o
  end,
  merge = function(parent, k, tv, ctx)
    if type(tv) ~= "table" then return 0 end
    local L = parent[k]
    if type(L) ~= "table" then L = {}; set(parent, k, L) end
    local n = 0
    stack[#stack + 1] = k
    if type(tv.trades) == "table" and C.Sync and C.Sync.MergeSection then
      local before = copy(L.trades)
      local a = C.Sync.MergeSection("trades", tv.trades) or 0
      if a > 0 then jdb("trades", before); n = n + a end
    end
    for _, f in ipairs({ "seen", "seenN" }) do
      if type(tv[f]) == "table" then
        L[f] = type(L[f]) == "table" and L[f] or {}
        for kk, vv in pairs(tv[f]) do
          if tonumber(vv) and num(vv) > num(L[f][kk]) then stack[#stack + 1] = f; set(L[f], kk, vv); stack[#stack] = nil end
        end
      end
    end

    if type(tv.look) == "table" then
      L.look = type(L.look) == "table" and L.look or {}
      for ck, lk in pairs(tv.look) do
        if type(lk) == "table" and type(lk.m) == "table" and num(lk.t) > num(type(L.look[ck]) == "table" and L.look[ck].t) then
          stack[#stack + 1] = "look"; set(L.look, ck, copy(lk)); stack[#stack] = nil
        end
      end
    end
    if type(tv.entries) == "table" then
      if type(L.entries) ~= "table" then L.entries = {} end
      stack[#stack + 1] = "entries"
      n = n + E.MergeList(L.entries, tv.entries, { key = keyOf("t", "kind", "id", "qty", "char"), sort = function(a, b) return num(a.t) < num(b.t) end }, "entries")
      stack[#stack] = nil

    end
    stack[#stack] = nil
    return n
  end,
})

rule("sessions", "fn", {
  collect = function(v, ctx)
    if type(v) ~= "table" then return nil end
    local o = {}
    for _, s in ipairs(v) do
      if type(s) == "table" and math.max(num(s.last), num(s.stop), num(s.start)) > ctx.since - DAY then o[#o + 1] = s end
    end
    return o
  end,
  merge = function(parent, k, tv, ctx)
    if type(tv) ~= "table" then return 0 end
    local L = parent[k]
    if type(L) ~= "table" then L = {}; set(parent, k, L) end
    return E.MergeList(L, tv, { key = keyOf("char", "start"), newer = function(a, b) return math.max(num(a.last), num(a.stop)) > math.max(num(b.last), num(b.stop)) end,
      sort = function(a, b) return num(a.start) > num(b.start) end, cap = 50 }, k)
  end,
})


local function marketCollect(v, ctx)
  if type(v) ~= "table" then return nil end
  local since = ctx.since
  local floor = since > 0 and since or (now() - E.FULL_DAYS * DAY)
  local out = {}
  for mk, m in pairs(v) do
    if type(m) == "table" then
      local o = { scanTime = m.scanTime, rows = m.rows, sig = m.sig, family = m.family, soldRows = m.soldRows }
      if num(m.scanTime) > since then


        local items = {}
        for id, it in pairs(type(m.items) == "table" and m.items or {}) do
          if type(it) == "table" then
            local c = {}
            for f2, v2 in pairs(it) do
              if f2 == "l" and type(v2) == "table" then
                local l = {}
                for i = 1, math.min(5, #v2) do l[i] = v2[i] end
                c.l = l
              elseif f2 ~= "sl" and f2 ~= "sxn" and f2 ~= "sxt" then c[f2] = v2 end
            end
            items[id] = c
          end
        end
        local vel = {}
        for id, v in pairs(type(m.vel) == "table" and m.vel or {}) do if type(v) == "table" and num(v.t) > since then vel[id] = v end end
        o.items = items; o.vel = vel; o.seen = m.seen
      end
      local dayFloor = math.floor(floor / DAY) - 2
      local hourFloor = math.floor(floor / 3600) - 2
      if type(m.history) == "table" then
        local h = {}
        for id, days in pairs(m.history) do
          if type(days) == "table" then
            local dd
            for day, e in pairs(days) do if tonumber(day) and day > dayFloor then dd = dd or {}; dd[day] = e end end
            if dd then h[id] = dd end
          end
        end
        o.history = h
      end
      if type(m.hourly) == "table" then
        local h = {}
        for id, hrs in pairs(m.hourly) do
          if type(hrs) == "table" then
            local hh
            for hr, e in pairs(hrs) do if tonumber(hr) and hr > hourFloor and type(e) == "table" then hh = hh or {}; hh[hr] = e end end
            if hh then h[id] = hh end
          end
        end
        o.hourly = h
      end
      if type(m.ticks) == "table" then
        local tk = {}
        for id, list in pairs(m.ticks) do
          if type(list) == "table" then
            local l
            for _, e in ipairs(list) do if type(e) == "table" and num(e[1]) > floor then l = l or {}; l[#l + 1] = e end end
            if l then tk[id] = l end
          end
        end
        o.ticks = tk
      end
      out[mk] = o
    end
  end
  return out
end
local function marketMerge(parent, k, tv, ctx)
  if type(tv) ~= "table" then return 0 end

  local keepJ = J
  J = nil
  local ok, n = pcall(E.MarketMergeInner, parent, k, tv, ctx)
  J = keepJ
  if not ok then error(n) end
  return n
end
function E.MarketMergeInner(parent, k, tv, ctx)
  local M = parent[k]
  if type(M) ~= "table" then M = {}; set(parent, k, M) end
  local n = 0
  stack[#stack + 1] = k
  for mk, o in pairs(tv) do
    if type(o) == "table" then
      local m = M[mk]
      if type(m) ~= "table" then m = {}; set(M, mk, m) end
      stack[#stack + 1] = mk
      local newer = num(o.scanTime) > num(m.scanTime)
      for _, f in ipairs({ "items", "vel", "seen" }) do
        if type(o[f]) == "table" then
          if type(m[f]) ~= "table" then set(m, f, {}) end
          stack[#stack + 1] = f
          for id, e in pairs(o[f]) do
            if f == "items" and newer and type(m[f][id]) == "table" and type(e) == "table" then
              for f2, v2 in pairs(e) do m[f][id][f2] = copy(v2) end; n = n + 1
            elseif f == "vel" and not (type(e) == "table" and e.f) then
            elseif m[f][id] == nil or (newer and f ~= "seen") then set(m[f], id, copy(e)); n = n + 1
            elseif f == "seen" and tonumber(e) and num(e) > num(m[f][id]) then set(m[f], id, e) end
          end
          stack[#stack] = nil
        end
      end
      if newer then
        for _, f in ipairs({ "scanTime", "rows", "sig", "family", "soldRows" }) do if o[f] ~= nil then set(m, f, o[f]) end end
      end
      for _, f in ipairs({ "history", "hourly" }) do
        if type(o[f]) == "table" then
          if type(m[f]) ~= "table" then set(m, f, {}) end
          stack[#stack + 1] = f
          for id, days in pairs(o[f]) do
            if type(days) == "table" then
              if type(m[f][id]) ~= "table" then set(m[f], id, {}) end
              stack[#stack + 1] = id
              for day, e in pairs(days) do if m[f][id][day] == nil then set(m[f][id], day, copy(e)); n = n + 1 end end
              stack[#stack] = nil
            end
          end
          stack[#stack] = nil
        end
      end
      if type(o.ticks) == "table" then
        if type(m.ticks) ~= "table" then set(m, "ticks", {}) end
        stack[#stack + 1] = "ticks"
        for id, l in pairs(o.ticks) do
          if type(l) == "table" then
            if type(m.ticks[id]) ~= "table" then set(m.ticks, id, {}) end
            stack[#stack + 1] = id
            local a = E.MergeList(m.ticks[id], l, { key = function(e) return tostring(e[1]) .. "|" .. tostring(e[2]) end,
              sort = function(x1, x2) return num(x1[1]) < num(x2[1]) end }, nil)
            stack[#stack] = nil
            n = n + a
          end
        end
        stack[#stack] = nil
      end
      stack[#stack] = nil
    end
  end
  stack[#stack] = nil
  return n
end
rule("markets", "fn", { collect = marketCollect, merge = marketMerge })


E.NEWEST_TOP = {}
do
  local function hasNewest(node)
    if not node then return false end
    if (node.rule and node.rule.k == "newest") or (node.deep and node.deep.k == "newest") then return true end
    for _, n in pairs(node.lit) do if hasNewest(n) then return true end end
    return node.star and hasNewest(node.star) or false
  end
  for k, n in pairs(ROOT.lit) do if hasNewest(n) then E.NEWEST_TOP[k] = true end end
end

return E
