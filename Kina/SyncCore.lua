-- Kina





















local _, C = ...
C = C or {}

local Core = {}
Core.__index = Core
C.SyncCore = Core

Core.PROTO = 1
Core.HEARTBEAT = 10
Core.RESEND = 8
Core.LEADER_TIMEOUT = 300
Core.MAX_RESEND = 25



local P1, P2 = 2147483629, 2147483587
local function hash(s)
  local a, b = 7, 11
  for i = 1, #s do
    local c = s:byte(i)
    a = (a * 131 + c) % P1
    b = (b * 137 + c) % P2
  end
  return string.format("%06x%06x", a % 16777216, b % 16777216)
end
Core.Hash = hash

local function fp(prev, ev)
  return hash(table.concat({ prev, ev.seq, ev.origin, ev.oseq, ev.kind, ev.t, ev.data }, "|"))
end

local function split(s)
  local out = {}
  for f in (s .. "|"):gmatch("([^|]*)|") do out[#out + 1] = f end
  return out
end
local function clean(s) return (tostring(s or ""):gsub("|", "")) end




function Core.new(env)
  return setmetatable({ env = env }, Core)
end
function Core:name() return self.env.me end
function Core:now() return self.env.now() end


local function newSession(sid, leader)
  return { sid = sid, leader = leader, chain = {}, head = 0, hash = "0", buf = {},
    outbox = {}, oseq = 0, seenOrig = {}, lastHB = 0, closed = false, startAt = 0, lastQ = 0 }
end

function Core:send(msg, to) self.env.send(msg, to) end
function Core:changed() if self.env.onChange then self.env.onChange(self) end end


function Core:Start(label, camp)
  local sid = clean(self:name()):sub(1, 6) .. string.format("%x", math.floor(self:now() * 10) % 2147483647)
  local s = newSession(sid, self:name())
  s.startAt = self:now()
  s.label, s.camp = clean(label), clean(camp)
  self.s = s
  self:append(self:name(), 0, "J", "")
  self:send(table.concat({ "I", sid, self:name(), s.label or "", s.camp or "" }, "|"))
  self:changed()
  return sid
end


function Core:Join(sid, leader)
  local s = newSession(sid, leader)
  self.s = s
  s.lastHB = self:now()
  s.lastJoin = self:now()
  self:send(table.concat({ "J", sid, self:name() }, "|"), leader)
  self:changed()
end


function Core:Resume(saved)
  self.s = saved
  saved.buf = saved.buf or {}
  saved.probe, saved.probeStart = nil, nil
  saved.lastHB = self:now()
  if saved.leader ~= self:name() then
    if self:Verify() then self:askFrom(saved.head + 1, saved.leader) end
  end
end

function Core:IsLeader() return self.s and self.s.leader == self:name() end


function Core:append(origin, oseq, kind, data)
  local s = self.s
  if not s or (s.closed and kind ~= "E") then return end
  local key = origin .. ":" .. oseq
  if oseq > 0 and s.seenOrig[key] then
    self:broadcast(s.chain[s.seenOrig[key]])
    return
  end

  if (kind == "L" or kind == "U") and self.env.price then
    local f = {}
    for x in (data .. ":"):gmatch("([^:]*):") do f[#f + 1] = x end
    local id = tonumber(f[1])
    local suffix = (kind == "L" and f[3] ~= "") and f[3] or nil
    local v = id and math.floor((self.env.price(id, suffix) or 0) + 0.5) or 0
    if kind == "L" then data = table.concat({ f[1] or "", f[2] or "1", f[3] or "", v }, ":")
    else data = table.concat({ f[1] or "", f[2] or "1", v }, ":") end
  end
  local ev = { seq = s.head + 1, origin = origin, oseq = oseq, kind = kind, data = clean(data),
    t = math.floor(self:now() - (s.startAt or self:now())) }

  if kind == "S" and data == "idle" then
    local lastK
    for _, e in ipairs(s.chain) do if e.kind == "K" then lastK = e.t end end
    if lastK then ev.t = math.min(ev.t, lastK + 60) end
  end


  if kind == "S" and (data == "boss" or data == "left") then
    local lastT
    for _, e in ipairs(s.chain) do if e.kind == "K" or e.kind == "L" or e.kind == "C" then lastT = e.t end end
    if lastT then ev.t = math.min(ev.t, lastT) end
  end
  ev.hash = fp(s.hash, ev)
  s.chain[ev.seq] = ev
  s.head, s.hash = ev.seq, ev.hash
  if oseq > 0 then s.seenOrig[key] = ev.seq end
  if kind == "S" then s.closed = true end

  if kind == "K" and self.env.onKill then pcall(self.env.onKill, ev.data) end
  if kind == "P" and not s.wrapping then
    s.pauses = s.pauses or {}
    local last = s.pauses[#s.pauses]
    if ev.data == "1" and not (last and not last.to) then s.pauses[#s.pauses + 1] = { from = math.floor(self:now()) }
    elseif ev.data == "0" and last and not last.to then last.to = math.floor(self:now()) end
  end
  self:broadcast(ev)
  self:ackOwn(ev)
  self:changed()
  return ev
end

function Core:broadcast(ev, to)
  if not ev then return end
  local s = self.s
  self:send(table.concat({ "E", s.sid, ev.seq, ev.origin, ev.oseq, ev.kind, ev.t, ev.hash, ev.data }, "|"), to)
end




local COUNTED = { L = true, C = true, K = true, U = true }
function Core:file(origin, oseq, kind, data, at)
  local s = self.s
  if not (at and COUNTED[kind] and oseq > 0) or s.seenOrig[origin .. ":" .. oseq] then
    return self:append(origin, oseq, kind, data)
  end
  local open, inPause
  for _, p in ipairs(s.pauses or {}) do
    if not p.to then open = p end
    if at >= p.from and (not p.to or at < p.to) then inPause = true end
  end
  if open and not inPause and at < open.from then
    s.wrapping = true
    self:append(self:name(), 0, "P", "0")
    local ev = self:append(origin, oseq, kind, data)
    self:append(self:name(), 0, "P", "1")
    s.wrapping = nil
    return ev
  end

  local away
  for _, w in ipairs((s.aways or {})[origin] or {}) do
    if at >= w.from and (not w.to or at < w.to) then away = true end
  end
  local ev = self:append(origin, oseq, kind, data)
  if ev and ((inPause and not open) or (away and (kind == "L" or kind == "U"))) then self:append(self:name(), 0, "E", ev.seq .. ":1") end
  return ev
end


function Core:members()
  local m = {}
  for _, ev in ipairs(self.s and self.s.chain or {}) do
    if ev.kind == "J" then m[ev.origin] = true elseif ev.kind == "Q" then m[ev.origin] = nil end
  end
  return m
end





function Core:Observe(kind, data)
  local s = self.s
  if not s or s.closed then return end
  s.oseq = s.oseq + 1

  s.mine = s.mine or {}
  s.mine[s.oseq] = kind .. ":" .. tostring(data or ""):match("^([^:]*)")


  s.mineAt = s.mineAt or {}
  s.mineAt[s.oseq] = math.floor(self:now())

  if kind == "S" and self:IsLeader() then s.stopData = data; self:beginStop(); return end
  if self:IsLeader() and s.settleUntil and self:now() < s.settleUntil then
    s.deferred = s.deferred or {}
    s.deferred[#s.deferred + 1] = { self:name(), s.oseq, kind, clean(data), math.floor(self:now()) }
  elseif self:IsLeader() then
    self:append(self:name(), s.oseq, kind, data or "")
  else
    s.outbox[s.oseq] = { kind = kind, data = clean(data), t = self:now(), at = math.floor(self:now()) }
    self:sendReport(s.oseq)
  end
end
function Core:sendReport(oseq)
  local s, o = self.s, self.s.outbox[oseq]
  if not o then return end
  o.t = self:now()

  self:send(table.concat({ "O", s.sid, self:name(), oseq, o.kind, o.data, o.at or "" }, "|"), s.leader)
end

function Core:ackOwn(ev)
  if ev.origin == self:name() and self.s.outbox[ev.oseq] then self.s.outbox[ev.oseq] = nil end
end



function Core:queueOwn(ev, sent)
  local s = self.s
  local data = ev.data
  if ev.kind == "L" or ev.kind == "U" then data = data:gsub(":%-?%d*$", "") end
  s.outbox[ev.oseq] = { kind = ev.kind, data = data, t = sent, at = s.mineAt and s.mineAt[ev.oseq], q = math.floor(self:now()) }
end



function Core:recoverOwn(old)
  local s, who, now = self.s, self:name(), self:now()
  if old.sid ~= s.sid or not s.mine then return end
  local function missing(origin, k, kind, data)
    return origin == who and COUNTED[kind] and type(k) == "number" and k > 0 and k <= s.oseq
      and not s.outbox[k] and type(data) == "string" and s.mine[k] == kind .. ":" .. data:match("^([^:]*)")
  end
  for _, ev in ipairs(old.chain or {}) do
    if missing(ev.origin, ev.oseq, ev.kind, ev.data) then
      self:queueOwn(ev, now + math.floor((ev.seq or 0) / Core.MAX_RESEND))
    end
  end
  for _, d in ipairs(old.deferred or {}) do
    if missing(d[1], d[2], d[3], d[4]) then
      s.outbox[d[2]] = { kind = d[3], data = d[4], t = 0, at = d[5], q = math.floor(now) }
    end
  end
end




function Core:truncate(from)
  local s = self.s
  for i = from, s.head do
    local ev = s.chain[i]
    if ev then
      if ev.origin == self:name() and ev.oseq > 0 and ev.kind ~= "S" then
        self:queueOwn(ev, 0)
      end
      if ev.oseq > 0 then s.seenOrig[ev.origin .. ":" .. ev.oseq] = nil end
    end
    s.chain[i] = nil
  end
  s.head = from - 1
  s.hash = s.head > 0 and s.chain[s.head].hash or "0"
  s.closed = false
  s.buf = {}
  s.probe, s.probeStart = nil, nil
end

function Core:askFrom(from, who)
  local s = self.s
  if not s then return end
  if self:now() - (s.lastQ or 0) < 2 then return end
  s.lastQ = self:now()


  s.askedTo = from + Core.BatchSize(self) - 1
  self:send(table.concat({ "Q", s.sid, from, self:name() }, "|"), who or s.leader)
end

function Core:takeEvent(ev)
  local s = self.s
  if ev.seq <= s.head then
    local mine = s.chain[ev.seq]
    if mine and mine.hash ~= ev.hash and not self:IsLeader() then

      self:truncate(ev.seq)
      s.lastQ = 0
      self:askFrom(s.head + 1)
    elseif mine and s.probe and ev.seq >= s.probe and not self:IsLeader() then

      s.probe = ev.seq + 1
      if s.probe > s.head then
        if (s.probeStart or 1) <= 1 then

          s.probe, s.probeStart = nil, nil
          s.lastQ = 0
          self:askFrom(s.head + 1)
        else
          s.probeStart = math.max(1, s.probeStart - 120)
          s.probe = s.probeStart
          s.lastQ = 0
          self:askFrom(s.probe)
        end
      elseif ev.seq >= (s.askedTo or 0) then
        s.lastQ = 0
        self:askFrom(s.probe)
      end
    end
    return
  end
  if ev.seq > s.head + 1 then
    s.buf[ev.seq] = ev
    self:askFrom(s.head + 1)
    return
  end
  if fp(s.hash, ev) ~= ev.hash then





    if not self:IsLeader() and s.head > 0 and not s.probe then
      s.probeStart = math.max(1, s.head - 59)
      s.probe = s.probeStart
      s.lastQ = 0
      self:askFrom(s.probe)
    end
    return
  end
  s.chain[ev.seq] = ev
  s.head, s.hash = ev.seq, ev.hash
  if ev.oseq > 0 then s.seenOrig[ev.origin .. ":" .. ev.oseq] = ev.seq end


  if s.mine and ev.origin == self:name() and ev.oseq > 0 and ev.kind ~= "J" and ev.kind ~= "S" and ev.kind ~= "Q" then
    local want = s.mine[ev.oseq]
    local got = ev.kind .. ":" .. tostring(ev.data or ""):match("^([^:]*)")
    if want ~= got then
      s.forged = (s.forged or 0) + 1
      if self.env.onForged then pcall(self.env.onForged, ev) end
    end
  end
  if ev.kind == "S" then s.closed = true; s.outbox = {}; s.mine = nil; s.mineAt = nil end
  self:ackOwn(ev)
  local nxt = s.buf[s.head + 1]
  s.buf[s.head + 1] = nil
  if nxt then return self:takeEvent(nxt) end
  if not self:IsLeader() and (s.leaderHead or 0) > s.head and s.head >= (s.askedTo or 0) then
    s.lastQ = 0
    self:askFrom(s.head + 1)
  end
  self:changed()
end


function Core:Receive(from, msg)
  local f = split(msg)
  local kind, sid = f[1], f[2]
  if kind == "I" then
    if self.env.onInvite and not (self.s and self.s.sid == sid) then self.env.onInvite(sid, f[3], f[4], f[5]) end
    return
  end
  local s = self.s
  if not s or s.sid ~= sid then return end
  if kind == "E" then


    if from ~= s.leader and not self:members()[from] then return end
    self:takeEvent({ seq = tonumber(f[3]), origin = f[4], oseq = tonumber(f[5]), kind = f[6], t = tonumber(f[7]),
      hash = f[8], data = f[9] or "" })
  elseif kind == "O" and self:IsLeader() then
    local origin = f[3]
    if origin ~= from then return end
    if not self:members()[origin] then return end
    s.following = s.following or {}; s.following[from] = self:now()
    if f[5] == "S" then s.stopData = (f[6] == "idle" or f[6] == "left") and f[6] or s.stopData; self:beginStop(); return end
    if s.settleUntil and self:now() < s.settleUntil then
      s.deferred = s.deferred or {}
      s.deferred[#s.deferred + 1] = { origin, tonumber(f[4]) or 0, f[5], f[6] or "", tonumber(f[7]) }
      return
    end
    self:file(origin, tonumber(f[4]) or 0, f[5], f[6] or "", tonumber(f[7]))
  elseif kind == "T" and not self:IsLeader() and from == s.leader then



    local now = self:now()
    if not s.tSentAt or now - s.tSentAt >= 6 then
      s.tSentAt = now
      for oseq in pairs(s.outbox) do self:sendReport(oseq) end
    end
    self:send(table.concat({ "M", s.sid, self:name(), s.oseq }, "|"), s.leader)
  elseif kind == "M" and self:IsLeader() then
    if f[3] == from and s.marks then s.marks[from] = tonumber(f[4]) or 0 end
  elseif kind == "J" and self:IsLeader() then
    if f[3] ~= from then return end
    if self.env.inGroup and not self.env.inGroup(from) then return end
    if not self:members()[from] then self:append(from, 0, "J", "") end

    self:serve(1, from)
  elseif kind == "Q" then
    local want, who = tonumber(f[3]) or 1, f[4]
    if who ~= from then return end
    if self:IsLeader() or s.serveAll then self:serve(want, from) end
  elseif kind == "H" then
    if from ~= s.leader then
      if not self:members()[from] then return end
      local theirHead = tonumber(f[3]) or 0
      if self:IsLeader() then



        local wins = theirHead > s.head or (theirHead == s.head and from:lower() < self:name():lower())


        if s.following and s.following[from] and self:now() - s.following[from] < 30 then wins = false end
        if theirHead > s.head + 300 then wins = false end
        if not wins then return end
        for _, d in ipairs(s.deferred or {}) do
          if d[1] == self:name() then s.outbox[d[2]] = { kind = d[3], data = d[4], t = 0, at = d[5], q = math.floor(self:now()) } end
        end
        s.deferred, s.settleUntil, s.stopping, s.announce = nil, nil, nil, nil
        s.leader = from
      elseif self:now() - (s.lastHB or 0) > 25
          or (f[7] == "L" and (not self.env.leaderGone or self.env.leaderGone(s.leader) or self:now() - (s.lastHB or 0) > 12)) then


        s.leader = from
      else return end
    end
    s.lastHB = self:now()
    local head, h = tonumber(f[3]) or 0, f[4]
    s.leaderHead = head
    s.leaderElapsed, s.leaderElapsedAt, s.leaderPaused = tonumber(f[5]) or 0, self:now(), f[6] == "1"
    if head > s.head then self:askFrom(s.head + 1)
    elseif head < s.head and f[7] == "L" then

      self:serve(head + 1, from)
    elseif head == s.head and h ~= s.hash then



      self:truncate(1)
      s.lastQ = 0
      self:askFrom(1)
    end
  end
end



function Core:beginStop()
  local s = self.s
  if s.closed or s.stopping then return end


  s.stopping, s.stopAt, s.marks, s.lastT = true, self:now() + 15, {}, 0
end
function Core:stopReady()
  local s = self.s
  if self:now() >= s.stopAt then return true end
  for name in pairs(self:members()) do
    if name ~= self:name() and not (self.env.leaderGone and self.env.leaderGone(name)) then
      local mark = s.marks[name]
      if not mark then return false end
      for k = 1, mark do if not s.seenOrig[name .. ":" .. k] then return false end end
    end
  end
  return true
end



function Core:Verify()
  local s = self.s
  if not s then return true end
  local prev = "0"
  for i = 1, s.head do
    local ev = s.chain[i]
    if not ev or fp(prev, ev) ~= ev.hash then
      if self:IsLeader() then return false end
      s.chain[i] = nil
      self:truncate(i)
      s.seenOrig = {}
      for k = 1, s.head do local e = s.chain[k]; if e.oseq > 0 then s.seenOrig[e.origin .. ":" .. e.oseq] = k end end
      s.lastQ = 0
      self:askFrom(i)
      self:changed()
      return false
    end
    prev = ev.hash
  end
  return true
end



function Core.BatchSize(node) return (node and node.env.sendBulk) and Core.MAX_RESEND_FAST or Core.MAX_RESEND end
Core.MAX_RESEND_FAST = 60

function Core:serve(from, to)
  local s = self.s
  local last = math.min(s.head, from + Core.BatchSize(self) - 1)
  if self.env.sendBulk and last > from then
    for i = from, last do
      local ev = s.chain[i]
      if ev then self.env.sendBulk(table.concat({ "E", s.sid, ev.seq, ev.origin, ev.oseq, ev.kind, ev.t, ev.hash, ev.data }, "|")) end
    end
    return
  end




  for i = from, last do self:broadcast(s.chain[i]) end
end


function Core:Tick()
  local s = self.s
  if not s then return end
  local now = self:now()
  if self:IsLeader() then

    if s.deferred and not (s.settleUntil and now < s.settleUntil) then
      local list = s.deferred
      s.deferred = nil
      for _, d in ipairs(list) do self:file(d[1], d[2], d[3], d[4], d[5]) end
    end



    if not s.closed and now - (s.lastInvite or 0) >= ((now - (s.startAt or now) < 180) and 30 or 60) then
      s.lastInvite = now
      self:send(table.concat({ "I", s.sid, self:name(), s.label or "", s.camp or "" }, "|"))
    end



    if not s.closed and self.env.present and now - (s.lastAway or 0) >= 5 then
      s.lastAway = now
      s.gone = s.gone or {}; s.aways = s.aways or {}
      for who in pairs(self:members()) do
        if who ~= self:name() then
          local list = s.aways[who]
          local open = list and list[#list] and not list[#list].to and list[#list]
          if self.env.present(who) then
            s.gone[who] = nil
            if open then open.to = now; self:append(self:name(), 0, "B", who) end
          else
            s.gone[who] = s.gone[who] or now
            if not open and now - s.gone[who] >= 120 then
              s.aways[who] = list or {}
              table.insert(s.aways[who], { from = s.gone[who] + 120 })
              self:append(self:name(), 0, "A", who)
            end
          end
        end
      end
    end
    if s.stopping and not s.closed then
      if self:stopReady() then
        s.stopping = nil
        self:append(self:name(), 0, "S", s.stopData or "")
      elseif now - (s.lastT or 0) >= 3 then
        s.lastT = now
        self:send(table.concat({ "T", s.sid }, "|"))
      end
    end

    if s.closed and now - (s.closedAt or now) > 180 then return end
    if s.closed and not s.closedAt then s.closedAt = now end
    if now - (s.lastBeat or 0) >= Core.HEARTBEAT then
      s.lastBeat = now
      self:send(table.concat({ "H", s.sid, s.head, s.hash, math.floor(self:Elapsed()), s.pausedNow and "1" or "0", s.announce and "L" or "" }, "|"))
      if not (s.settleUntil and now < s.settleUntil) then s.announce = nil end
    end
    return
  end

  if not s.closed and not self:members()[self:name()] and now - (s.lastJoin or 0) >= Core.RESEND then
    s.lastJoin = now
    self:send(table.concat({ "J", s.sid, self:name() }, "|"), s.leader)
  end

  if now - (s.lastVerify or 0) >= 60 then s.lastVerify = now; if not self:Verify() then return end end

  if now - (s.lastHB or now) > 25 and now - (s.lastQ or 0) > 25 then self:askFrom(s.head + 1) end

  if s.probe and now - (s.lastQ or 0) >= 8 then self:askFrom(s.probe) end

  for oseq, o in pairs(s.outbox) do
    if now - (o.t or 0) >= Core.RESEND then self:sendReport(oseq) end
  end





  local gone = self.env.leaderGone and self.env.leaderGone(s.leader)
  if gone then s.goneSince = s.goneSince or now else s.goneSince = nil end
  gone = gone and now - s.goneSince >= 10


  local grouped = not self.env.grouped or self.env.grouped()


  if not grouped then s.lastHB = now end
  if not s.closed and grouped and (gone or now - (s.lastHB or now) > Core.LEADER_TIMEOUT) then
    s.goneSince = nil
    local order = {}
    for name in pairs(self:members()) do if name ~= s.leader then order[#order + 1] = name end end
    table.sort(order, function(a, b) return a:lower() < b:lower() end)
    if order[1] == self:name() then
      s.leader = self:name()
      s.announce = true
      s.settleUntil = now + 25


      s.deferred = s.deferred or {}
      local mine = {}
      for oseq in pairs(s.outbox) do mine[#mine + 1] = oseq end
      table.sort(mine)
      for _, oseq in ipairs(mine) do
        local o = s.outbox[oseq]
        s.deferred[#s.deferred + 1] = { self:name(), oseq, o.kind, o.data, o.at }
      end
      s.outbox = {}
      s.startAt = now - (s.chain[s.head] and s.chain[s.head].t or 0)
      s.lastBeat = 0
      self:changed()
    elseif order[1] then
      s.leader = order[1]
      s.lastHB = now
    end
  end
end



function Core:Elapsed()
  local s = self.s
  if not s then return 0 end
  local secs, pausedAt = 0, nil
  local lastT = 0
  for _, ev in ipairs(s.chain) do
    if ev.kind == "P" then
      if ev.data == "1" and not pausedAt then pausedAt = ev.t
      elseif ev.data == "0" and pausedAt then secs = secs - (ev.t - pausedAt); pausedAt = nil end
    end
    lastT = ev.t
    if ev.kind == "S" then break end
  end
  local endT
  if s.closed then endT = lastT
  elseif self:IsLeader() then endT = self:now() - (s.startAt or self:now())
  else endT = (s.leaderElapsed or lastT) + (s.leaderElapsedAt and not s.leaderPaused and (self:now() - s.leaderElapsedAt) or 0) end
  if pausedAt then endT = pausedAt end
  s.pausedNow = pausedAt ~= nil
  return math.max(0, endT + secs)
end





function Core.Totals(s, reprice)
  local out = { coin = 0, items = 0, used = 0, kills = 0, byLooter = {}, coinBy = {}, members = {}, events = 0 }
  if not s then return out end
  local excluded, paused = Core.Excluded(s), false
  local kills = {}

  local disputed = {}
  for _, ev in ipairs(s.chain) do
    if ev.kind == "V" then
      local seq, per = (ev.data or ""):match("^(%d+):(%d+)$")
      local tgt = seq and s.chain[tonumber(seq)]

      if tgt and tgt.origin ~= ev.origin then disputed[tonumber(seq)] = tonumber(per) end
    end
  end
  out.disputed = disputed

  local unitVal = {}
  for _, ev in ipairs(s.chain) do
    if ev.kind == "L" and not excluded[ev.seq] then
      local id, _, sfx, v = (ev.data or ""):match("^(%d*):(%d*):([^:]*):(%-?%d*)$")
      id = tonumber(id)
      if reprice and id then v = reprice(id, sfx ~= "" and sfx or nil) end
      if id and not unitVal[id] then unitVal[id] = tonumber(v) or 0 end
    end
  end




  local present, owed = {}, {}
  local function share(origin, val)
    local n = 0
    for _ in pairs(present) do n = n + 1 end
    if not present[origin] then n = n + 1 end
    for who in pairs(present) do owed[who] = (owed[who] or 0) + val / n end
    if not present[origin] then owed[origin] = (owed[origin] or 0) + val / n end
  end
  for _, ev in ipairs(s.chain) do
    out.events = out.events + 1
    local k = ev.kind
    if k == "J" then out.members[ev.origin] = true; out.byLooter[ev.origin] = out.byLooter[ev.origin] or 0; present[ev.origin] = true
    elseif k == "Q" then out.members[ev.origin] = nil; present[ev.origin] = nil
    elseif (k == "A" or k == "B") and (ev.oseq or 0) == 0 and out.members[ev.data or ""] then

      if k == "A" then present[ev.data] = nil else present[ev.data] = true end
    elseif k == "P" then paused = ev.data == "1"
    elseif k == "N" then



      if ev.origin == (s.chain[1] and s.chain[1].origin) and not out.looted then out.noSplit = true
      else out.nVotes = out.nVotes or {}; out.nVotes[ev.origin] = true end
    elseif not paused and not excluded[ev.seq] then
      if k == "L" then
        out.looted = true
        local lid, n, lsfx, v = ev.data:match("^(%d*):(%d*):([^:]*):(%-?%d*)$")
        if reprice and tonumber(lid) then v = reprice(tonumber(lid), lsfx ~= "" and lsfx or nil) end
        if disputed[ev.seq] then v = disputed[ev.seq] end
        local val = (tonumber(n) or 1) * (tonumber(v) or 0)
        out.items = out.items + val
        out.byLooter[ev.origin] = (out.byLooter[ev.origin] or 0) + val
        share(ev.origin, val)
      elseif k == "C" then
        local c = tonumber(ev.data) or 0
        out.coin = out.coin + c
        out.coinBy[ev.origin] = (out.coinBy[ev.origin] or 0) + c
      elseif k == "U" then
        local _, n, v = ev.data:match("^(%d*):(%d*):(%-?%d*)$")
        local val = (tonumber(n) or 1) * (tonumber(v) or 0)


        out.used = out.used + val
      elseif k == "D" then


        local gid, gn = (ev.data or ""):match("^(%d+):(%d*)")
        gid = tonumber(gid)
        local per = gid and unitVal[gid]
        if per then
          local val = per * (tonumber(gn) or 1)
          out.items = out.items - val
          out.byLooter[ev.origin] = (out.byLooter[ev.origin] or 0) - val
          share(ev.origin, -val)
          out.deSwaps = (out.deSwaps or 0) + 1
        end
      elseif k == "K" then

        local key = ev.data
        if key ~= "" and not kills[key] then kills[key] = true; out.kills = out.kills + 1 end
      end
    end
  end


  do
    local held, total, n = {}, 0, 0
    for who, v in pairs(out.byLooter) do held[who] = v; total = total + v; n = n + 1 end
    out.heldBy = held
    local avg = n > 0 and total / n or 0
    local adj = {}
    for who, v in pairs(held) do adj[who] = v - (owed[who] or 0) + avg end
    out.byLooter = adj
    out.owedBy = owed
  end
  if out.nVotes and not out.noSplit then
    local by = {}
    for who, v in pairs(out.byLooter) do by[who] = math.floor(v + 0.5) end
    local _, _, transfers = Core.Split(by)
    local all = #transfers > 0
    for _, tr in ipairs(transfers) do if not out.nVotes[tr.to] then all = false end end
    if all or #transfers == 0 then out.noSplit = true end
  end
  out.net = out.coin + out.items
  out.paused, out.closed = paused, s.closed
  out.noSplit = true
  return out
end




function Core.Excluded(s)
  local ex = {}
  for _, ev in ipairs(s and s.chain or {}) do
    if ev.kind == "E" then
      local q, on = (ev.data or ""):match("^(%d+):(%d)$")
      local tgt = q and s.chain[tonumber(q)]
      if tgt and not (on == "1" and (ev.oseq or 0) > 0 and tgt.origin == ev.origin and (tgt.kind == "L" or tgt.kind == "C")) then
        ex[tonumber(q)] = (on == "1") or nil
      end
    end
  end
  return ex
end



function Core.Split(by)
  local total, n = 0, 0
  for _, v in pairs(by) do total = total + v; n = n + 1 end
  local each = n > 0 and total / n or 0
  local pay, get = {}, {}
  for who, v in pairs(by) do
    local d = v - each
    if d > 0.5 then pay[#pay + 1] = { who = who, amt = d } elseif d < -0.5 then get[#get + 1] = { who = who, amt = -d } end
  end
  table.sort(pay, function(a, b) return a.amt > b.amt or (a.amt == b.amt and a.who < b.who) end)
  table.sort(get, function(a, b) return a.amt > b.amt or (a.amt == b.amt and a.who < b.who) end)
  local transfers, i, j = {}, 1, 1
  while pay[i] and get[j] do
    local amt = math.min(pay[i].amt, get[j].amt)
    transfers[#transfers + 1] = { from = pay[i].who, to = get[j].who, amt = math.floor(amt + 0.5) }
    pay[i].amt = pay[i].amt - amt; get[j].amt = get[j].amt - amt
    if pay[i].amt <= 0.5 then i = i + 1 end
    if get[j].amt <= 0.5 then j = j + 1 end
  end
  return total, each, transfers
end

return Core
