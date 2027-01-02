-- Kina







local _, C = ...
local N = {}
C.Net = N
N.PREFIX = "KinaNet"



if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, N.PREFIX) end
N.CHANNEL = "KinaNetwork"
N.ONLINE_HOLD = 20 * 60
N.ANNOUNCE_EVERY = 15 * 60




N.DEVELOPERS = {
  "Deputize Deez",
  "Deputy Hybana",
  "Avic Hybana",
  "Kina Hybana",
  "Hybana Kedavra",
}

local function short(name)
  if type(name) ~= "string" then return "" end
  if Ambiguate then local ok, s = pcall(Ambiguate, name, "short"); if ok and s then name = s end end
  return (name:gsub("%-.*$", ""))
end
N.Short = short


function N.IsDeveloper(name)
  local s = short(name):lower()
  if s == "" then return false end
  for _, d in ipairs(N.DEVELOPERS) do
    d = d:lower()
    if d == s then return true end
    if not s:find(" ", 1, true) and d:match("^(%S+)") == s then return true end
  end
  return false
end
function N.Me() return (UnitName and UnitName("player")) or "?" end


N.meFull = nil




local function svNames()
  local d = C.db
  if not d then return nil end
  d.surnames = type(d.surnames) == "table" and d.surnames or {}
  d.meFull = type(d.meFull) == "table" and d.meFull or {}
  return d
end
local function charKey() return C.charKey or N.Me() end
function N.MeFull()
  if N.meFull then return N.meFull end
  local d = svNames()
  local saved = d and d.meFull[charKey()]
  if saved and saved:lower():match("^(%S+)") == N.Me():lower() then N.meFull = saved; return saved end
  return N.Me()
end
local nSur = 0
function C.LearnName(full)
  if type(full) ~= "string" then return end
  full = full:gsub("%-.*$", "")
  local f, sur = full:match("^(%a+) (%a[%a' ]*)$")
  if not (f and sur) or #sur > 24 then return end
  local d = svNames()
  if not d then return end
  local k = f:lower()
  if d.surnames[k] == sur then return end
  if d.surnames[k] == nil then
    nSur = nSur + 1
    if nSur > 50 then
      nSur = 0
      local n = 0; for _ in pairs(d.surnames) do n = n + 1 end
      if n > 3000 then for key in pairs(d.surnames) do d.surnames[key] = nil; n = n - 1; if n <= 2500 then break end end end
    end
  end
  d.surnames[k] = sur
end


function C.FullName(name)
  if name == nil then return N.MeFull() end
  if type(name) ~= "string" then return tostring(name) end
  local first = name:gsub("%-.*$", "")
  if first:find(" ", 1, true) then return first end
  if first:lower() == N.Me():lower() then
    local mine = N.MeFull()
    if mine:find(" ", 1, true) then return mine end
  end
  local d = svNames()
  local sur = d and d.surnames[first:lower()]
  return sur and (first .. " " .. sur) or first
end
local sentRecently = {}
local function isMe(from, msg)
  local f, me = from:lower(), N.Me():lower()
  if f == me or (N.meFull and f == N.meFull:lower()) then
    if msg and sentRecently[msg] then N.lastEcho = C.Now() end
    return true
  end
  if f:match("^(%S+)") == me and msg and sentRecently[msg] and C.Now() - sentRecently[msg] < 60 then
    N.meFull = from
    local d = svNames(); if d then d.meFull[charKey()] = from end
    N.lastEcho = C.Now()
    return true
  end
  return false
end
N.IsMe = isMe
function N.IAmDeveloper() return N.IsDeveloper(N.Me()) end
function N.Enabled() return not (C.settings and C.settings.netOff) end















N.CHANNELS = { "KinaNetwork", "KinaNetworkB", "KinaNetworkC", "KinaNetworkD", "KinaNetworkE" }
N.RELAY = "KinaRelay"
N.current = 1
N.CHANNEL = N.CHANNELS[1]
local INVALID = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.InvalidChannel or 7
local function rawId(name)
  if not GetChannelName then return nil end
  local id = GetChannelName(name)
  if type(id) == "number" and id > 0 then return id end
  return nil
end

local function disabled(name)
  if not GetChannelList then return false end
  local list = { GetChannelList() }
  name = name:lower()
  for i = 1, #list, 3 do
    if type(list[i + 1]) == "string" and list[i + 1]:lower() == name then return list[i + 2] == true end
  end
  return false
end
N.Disabled = disabled
N.refusedAt = nil
local function channelId()
  local id = rawId(N.CHANNEL)
  if not id or disabled(N.CHANNEL) then return nil end
  if N.refusedAt and C.Now() - N.refusedAt < 120 then return nil end
  return id
end
N.ChannelId = channelId
local function channelCount()
  if not GetChannelList then return 0 end
  return math.floor(select("#", GetChannelList()) / 3)
end

local function hideFromChat()
  if not (ChatFrame_RemoveChannel and NUM_CHAT_WINDOWS) then return end
  for i = 1, NUM_CHAT_WINDOWS do
    local cf = rawget(_G, "ChatFrame" .. i)
    if cf then
      for _, nm in ipairs(N.CHANNELS) do if rawId(nm) then pcall(ChatFrame_RemoveChannel, cf, nm) end end
      if rawId(N.RELAY) then pcall(ChatFrame_RemoveChannel, cf, N.RELAY) end
    end
  end
end
N.HideFromChat = hideFromChat
local function joinName(name)
  local join = JoinTemporaryChannel or JoinChannelByName
  if join then pcall(join, name) end
end
local function leaveName(name)
  if rawId(name) and LeaveChannelByName then N.leaving = true; pcall(LeaveChannelByName, name); N.leaving = nil end
end
local function note(msg) if C.NetNote then pcall(C.NetNote, msg) end end

function N.Which(name)
  if type(name) ~= "string" then return nil end
  name = name:gsub("^%d+%.%s*", ""):lower()
  if name == N.RELAY:lower() then return "relay" end
  for i, nm in ipairs(N.CHANNELS) do if nm:lower() == name then return i end end
  return nil
end


function N.NextChannel(why)
  leaveName(N.CHANNEL)
  N.refusedAt = nil
  if N.current >= #N.CHANNELS then
    N.gaveUp = true
    note("couldn't join any Kina channel (" .. tostring(why) .. "); trying again in 10 minutes")
    return
  end
  N.current = N.current + 1
  N.CHANNEL = N.CHANNELS[N.current]
  N.joinedNoted, N.joinTries = false, 0
  note(N.CHANNELS[N.current - 1] .. " " .. tostring(why) .. "; moving to " .. N.CHANNEL)
  N.Join()
end

N.joinTries = 0
function N.Join()
  if not N.Enabled() then return end
  if channelId() then N.joinTries = 0; hideFromChat(); return true end
  if N.gaveUp then return end
  N.joinTries = N.joinTries + 1





  if rawId(N.CHANNEL) and disabled(N.CHANNEL) and N.joinTries > 4 then return N.NextChannel("is too busy to let you in") end
  joinName(N.CHANNEL)
  if C.After then C.After(2, function()
    hideFromChat()
    local id = channelId()
    if id and not N.joinedNoted then
      N.joinedNoted = true
      note("joined the Kina network (" .. N.CHANNEL .. ", channel " .. id .. ")")
      if N.Presence then N.Presence() end
    elseif not id and N.joinTries == 3 and channelCount() >= 18 then
      note("can't join the Kina network: you're in nearly every chat channel the game allows (20)")
    end
  end) end
end
function N.Joined() return channelId() ~= nil end


local LOCKED = { WRONG_PASSWORD = true, BANNED = true, NOT_ALLOWED_IN_CHANNEL = true }
local noticeFrame = CreateFrame("Frame")
noticeFrame:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
noticeFrame:SetScript("OnEvent", function(_, _, notice, _, _, fullName, _, _, _, _, chanName)
  local which = N.Which(chanName) or N.Which(fullName)
  if not which then return end
  if which == "relay" then
    if LOCKED[notice] and N.Relay then N.Relay.Blocked() end
    return
  end
  if which == N.trying then
    if notice == "YOU_JOINED" or notice == "YOU_CHANGED" then N.LetIn(which)
    elseif LOCKED[notice] then leaveName(N.CHANNELS[which]); N.trying = nil; N.TryEarlier(which + 1) end
    return
  end
  if which ~= N.current then return end
  if LOCKED[notice] then N.NextChannel(notice == "NOT_ALLOWED_IN_CHANNEL" and "is too busy to let you in" or "is locked")
  elseif notice == "YOU_LEFT" and not N.leaving then if C.After then C.After(2, N.Join) end end
end)



function N.TryEarlier(i)
  i = i or 1
  if i >= N.current or not N.Enabled() then N.trying = nil; return end
  N.trying = i
  joinName(N.CHANNELS[i])
  if C.After then C.After(4, function()
    if N.trying ~= i then return end
    if rawId(N.CHANNELS[i]) and not disabled(N.CHANNELS[i]) then N.LetIn(i)
    else leaveName(N.CHANNELS[i]); N.trying = nil; N.TryEarlier(i + 1) end
  end) end
end
function N.LetIn(i)
  N.trying = nil
  if i >= N.current then return end
  local was = N.CHANNEL
  N.current, N.CHANNEL, N.refusedAt = i, N.CHANNELS[i], nil
  leaveName(was)
  hideFromChat()
  note("back on " .. N.CHANNEL .. " (left " .. was .. ")")
  if N.Relay then N.Relay.Reset() end
  if N.Presence then N.Presence() end
end
function N.Retry()
  if not N.Enabled() then return end
  if N.gaveUp then N.gaveUp = false; N.current, N.CHANNEL, N.joinTries = 1, N.CHANNELS[1], 0; return N.Join() end
  if N.current > 1 and not N.trying then N.TryEarlier(1) end
end





local queue = {}
local tokens, acc = 6, 0
local THROTTLED = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddonMessageThrottle
local sender = CreateFrame("Frame")
sender:Hide()
local function sendOne(item)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return true end
  local ok, res
  if item.kind == "CHANNEL" then
    local id = channelId()
    if not id then

      item.t0 = item.t0 or C.Now()
      if C.Now() - item.t0 > 600 then return true end
      N.Join()
      return "wait"
    end
    ok, res = pcall(C_ChatInfo.SendAddonMessage, N.PREFIX, item.msg, "CHANNEL", tostring(id))
    if ok and res == INVALID then

      N.refusedAt = C.Now()
      item.t0 = item.t0 or C.Now()
      N.Join()
      return "wait"
    end
    if ok and N.Relay and N.Relay.IsRelay() then N.Relay.Lift(N.MeFull(), item.msg) end
  elseif item.kind == "GROUP" then

    local where = (IsInRaid and IsInRaid()) and "RAID" or ((IsInGroup and IsInGroup()) and "PARTY" or nil)
    if not where then return true end
    ok, res = pcall(C_ChatInfo.SendAddonMessage, N.PREFIX, item.msg, where)
    if ok and THROTTLED and res == THROTTLED then return false end
    return true
  elseif item.kind == "RELAY" then
    local rid = rawId(N.RELAY)
    if not rid or disabled(N.RELAY) then return true end
    ok, res = pcall(C_ChatInfo.SendAddonMessage, N.PREFIX, item.msg, "CHANNEL", tostring(rid))
    if ok and C.NetLog then pcall(C.NetLog, "out", "RELAY", nil, item.msg, true) end
    if ok and THROTTLED and res == THROTTLED then return false end
    return true
  else

    if (C.IsGone and C.IsGone(item.to)) or not (N.Heard(item.to) or (C.CanWhisper and C.CanWhisper(item.to))) then return true end
    ok, res = pcall(C_ChatInfo.SendAddonMessage, N.PREFIX, item.msg, "WHISPER", N.WhisperName(item.to))
  end
  if ok and THROTTLED and res == THROTTLED then return false end
  if ok and item.kind == "CHANNEL" then sentRecently[item.msg] = C.Now() end
  if ok and C.NetLog then pcall(C.NetLog, "out", item.kind == "CHANNEL" and "CHANNEL" or "WHISPER", item.to, item.msg, true) end
  return true
end

if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function()
  local now = C.Now()
  for m, t in pairs(sentRecently) do if now - t > 60 then sentRecently[m] = nil end end
end) end
C.GuardScript(sender, "OnUpdate", "Net:357", function(self, el)
  acc = acc + el
  if acc >= 1 then acc = acc - 1; tokens = math.min(6, tokens + 1) end
  if #queue == 0 then self:Hide(); return end

  if InCombatLockdown and InCombatLockdown() and IsInInstance and IsInInstance() then return end





  local now = C.Now()
  while tokens >= 1 and queue[1] do
    local idx = 1
    if now < (N.chanWaitUntil or 0) then
      idx = nil
      for i, it in ipairs(queue) do if it.kind ~= "CHANNEL" then idx = i; break end end
      if not idx then break end
    end
    local item = table.remove(queue, idx)
    tokens = tokens - 1
    local r = sendOne(item)
    if r == "wait" then
      table.insert(queue, idx, item)
      N.chanWaitUntil = now + 3
    elseif not r then table.insert(queue, idx, item); tokens = 0; break end
  end
end)
N.Queued = function() return #queue end
local function push(item)
  if #queue > 3000 then return end

  if item.urgent then
    local pos = 1
    while queue[pos] and queue[pos].urgent do pos = pos + 1 end
    table.insert(queue, pos, item)
  elseif item.first then

    local pos = 1
    while queue[pos] and (queue[pos].urgent or queue[pos].first) do pos = pos + 1 end
    table.insert(queue, pos, item)
  else queue[#queue + 1] = item end
  sender:Show()
end
function N.Broadcast(msg) if N.Enabled() then push({ kind = "CHANNEL", msg = msg, urgent = true }) end end

function N.ToGroup(msg)
  if N.Enabled() and IsInGroup and IsInGroup() then push({ kind = "GROUP", msg = msg, urgent = true }) end
end


function N.TellGroup(to, msg)
  if not (N.Enabled() and to and C.InGroupName and C.InGroupName(to)) then return false end
  local w = "T|" .. short(to) .. "|" .. msg
  if #w > 255 then return false end
  push({ kind = "GROUP", msg = w, urgent = true })
  return true
end

function N.TellAny(to, msg)
  local a = N.Tell(to, msg)
  local b = N.TellGroup(to, msg)
  return a or b
end

function N.BroadcastBulk(msg, first) if N.Enabled() and #msg <= 255 then push({ kind = "CHANNEL", msg = msg, first = first and true or nil }) end end

local heard = {}
N.heard = heard


N.whisperAs = {}
function N.WhisperName(to)
  if type(to) ~= "string" then return to end
  local known = N.whisperAs[short(to):lower()]
  if known then return known end
  local name, realm = to:match("^([^%-]+)%-?(.*)$")
  name = (name or to):match("^(%S+)") or name
  return (realm and realm ~= "") and (name .. "-" .. realm) or name
end
function N.Heard(name) local t = heard[short(name):lower()]; return t and (C.Now() - t) < 5 * 60 end

function N.Gone(name)
  local k = (C.FirstName and C.FirstName(name)) or short(name):lower()
  for n in pairs(heard) do if ((C.FirstName and C.FirstName(n)) or n) == k then heard[n] = nil end end
  for i = #queue, 1, -1 do
    local it = queue[i]
    if it.kind == "WHISPER" and it.to and ((C.FirstName and C.FirstName(it.to)) or it.to) == k then table.remove(queue, i) end
  end
end
function N.Tell(to, msg, bulk)
  if not (N.Enabled() and to and (N.Heard(to) or (C.InGroupName and C.InGroupName(to)))) then return false end
  if #msg > 255 then return false end
  push({ kind = "WHISPER", to = to, msg = msg, urgent = not bulk })
  return true
end


local handlers = {}

function N.On(kind, fn) handlers[kind] = handlers[kind] or {}; table.insert(handlers[kind], fn) end
N._handlers = handlers
local function split(msg)
  local out = {}
  for f in (msg .. "|"):gmatch("([^|]*)|") do out[#out + 1] = f end
  return out
end
N.Split = split
local function dispatch(from, msg, how)

  if how ~= "POST" then heard[from:lower()] = C.Now(); C.LearnName(from) end
  local kind = msg:match("^([^|]+)")
  for _, fn in ipairs(handlers[kind or ""] or {}) do
    local ok, err = pcall(fn, from, split(msg), msg, how)
    if not ok and C.LogError then C.LogError("net " .. tostring(kind), err) end
  end
end
N.Dispatch = dispatch

local relayed = {}
function N.SeenRelayed(origin, inner)
  local k = origin:lower() .. "\1" .. inner
  local now = C.Now()
  if relayed[k] and now - relayed[k] < 120 then return true end
  relayed[k] = now
  return false
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(120, function()
  local now = C.Now()
  for k, t in pairs(relayed) do if now - t > 120 then relayed[k] = nil end end
end) end
C.On("CHAT_MSG_ADDON", function(_, prefix, msg, how, sender, _target, _zone, _localId, chanName)
  if prefix ~= N.PREFIX or type(msg) ~= "string" or type(sender) ~= "string" then return end
  if how == "CHANNEL" and not N.Enabled() then return end
  local from = short(sender)
  local which = how == "CHANNEL" and N.Which(chanName) or nil
  if which == "relay" then
    if not isMe(from, msg) and N.Relay then N.Relay.OnHub(from, msg) end
    return
  end
  if how == "CHANNEL" and which == N.current then N.refusedAt = nil; N.lastHeard = C.Now() end
  if isMe(from, msg) then return end
  if how == "CHANNEL" and which and which ~= N.current then return end

  do
    local to, inner = msg:match("^T|([^|]+)|(.+)$")
    if to then
      local mine = to:lower() == N.Me():lower() or (N.meFull and to:lower() == N.meFull:lower())
        or to:lower():match("^(%S+)") == N.Me():lower()
      if not mine then return end
      if C.NetLog then pcall(C.NetLog, "in", how, from, inner, true) end
      return dispatch(from, inner, how)
    end
  end

  local origin, inner = msg:match("^W|([^|]+)|(.+)$")
  if origin then
    if isMe(origin, inner) or N.SeenRelayed(origin, inner) then return end
    if C.NetLog then pcall(C.NetLog, "in", "RELAYED", origin, inner, true, from) end
    return dispatch(origin, inner, how)
  end
  do
    local nm, realm = tostring(sender):match("^([^%-]+)%-?(.*)$")
    nm = nm and nm:match("^(%S+)") or nm
    if nm then N.whisperAs[from:lower()] = (realm and realm ~= "") and (nm .. "-" .. realm) or nm end
  end
  if C.NetLog then pcall(C.NetLog, "in", how == "CHANNEL" and N.CHANNEL or how, from, msg, true) end
  if how == "CHANNEL" and N.Relay and N.Relay.IsRelay() then N.Relay.Lift(from, msg) end
  dispatch(from, msg, how)
end)












local R = {}
N.Relay = R
R.on = false
R.started = nil
R.lastRN = 0
R.blockedUntil = 0
R.hubRelays = {}
R.TRAVEL = { P = true, V = true, O = true, PS = true, PQ = true, PZB = true, PZ = true, PZE = true, X = true, XA = true, RT = true }
function R.IsRelay() return R.on and rawId(N.RELAY) ~= nil and not disabled(N.RELAY) end
local function relayPush(msg) push({ kind = "RELAY", msg = msg, urgent = not msg:find("^W|[^|]+|PZ") }) end

function R.Others()
  local n, now = 0, C.Now()
  for _, r in pairs(R.hubRelays) do if now - r.t < 180 and r.ch ~= N.current then n = n + 1 end end
  return n
end
function R.Lift(origin, msg)
  local kind = msg:match("^([^|]+)")
  if not R.TRAVEL[kind or ""] then return end
  if R.Others() == 0 then return end
  local w = "W|" .. origin .. "|" .. msg
  if #w > 255 then return end
  relayPush(w)
end
function R.OnHub(from, msg)
  local ch, st = msg:match("^RN|(%d+)|(%w+)")
  if ch then R.hubRelays[from:lower()] = { name = from, ch = tonumber(ch), t = C.Now() }; return end
  if not R.IsRelay() then return end
  local origin, inner = msg:match("^W|([^|]+)|(.+)$")
  if not origin or isMe(origin, inner) or N.SeenRelayed(origin, inner) then return end
  if C.NetLog then pcall(C.NetLog, "in", "RELAYED", origin, inner, true, from) end
  if channelId() then push({ kind = "CHANNEL", msg = msg, urgent = not inner:find("^PZ") }) end
  dispatch(origin, inner, "CHANNEL")
end
local function standDown(why)
  if not R.on then return end
  R.on, R.started = false, nil
  leaveName(N.RELAY)
  note("stopped relaying (" .. why .. ")")
end
function R.Blocked() R.blockedUntil = C.Now() + 30 * 60; standDown("the relay channel turned you away") end
function R.Reset() standDown("changed channel"); R.lastRN = C.Now() end
local function mayRelay()
  if not (N.Enabled() and channelId()) then return false end
  if C.Now() < R.blockedUntil then return false end
  if IsInInstance and IsInInstance() then return false end
  if not R.on and channelCount() > 15 then return false end
  return true
end
N.On("RN", function(from, f)
  local st = tonumber(f[3] or "", 16) or 0
  if tonumber(f[2]) ~= N.current then return end
  R.lastRN = C.Now()

  if R.on and (st < (R.started or 0) or (st == R.started and from:lower() < N.MeFull():lower())) then
    standDown("another Kina relays this channel")
  end
end)
N.joinedAt = nil
function R.Tick()
  local now = C.Now()
  if not mayRelay() then standDown("not available"); N.joinedAt = nil; return end
  N.joinedAt = N.joinedAt or now
  if R.on then
    if not rawId(N.RELAY) then joinName(N.RELAY) end

    if now - (R.lastSent or 0) < 150 then return end
    R.lastSent = now
    local msg = "RN|" .. N.current .. "|" .. string.format("%x", math.floor(R.started or now))
    N.Broadcast(msg)
    relayPush(msg)
    return
  end
  if now - N.joinedAt < 120 or now - R.lastRN < 180 then return end

  local h = 0
  for i = 1, #N.MeFull() do h = (h * 31 + N.MeFull():byte(i)) % 41 end
  if C.After then C.After(h, function()
    if R.on or C.Now() - R.lastRN < 180 or not mayRelay() then return end
    R.on, R.started = true, C.Now()
    joinName(N.RELAY)
    if C.After then C.After(3, hideFromChat) end
    note("relaying this channel (" .. N.CHANNEL .. ") to the other Kina channels")
    R.Tick()
  end) end
end
C.On("PLAYER_ENTERING_WORLD", function() if IsInInstance and IsInInstance() then standDown("in an instance") end end)


N.devSeen = nil
N.devName = nil
N.devShown = false
N.devLook = nil


function N.DevInGroup()
  if not (IsInGroup and IsInGroup() and UnitName) then return nil end
  local raid = IsInRaid and IsInRaid()
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  for i = 1, raid and n or math.max(0, n - 1) do
    local nm = UnitName((raid and "raid" or "party") .. i)
    if nm and N.IsDeveloper(nm) and not (UnitIsConnected and not UnitIsConnected((raid and "raid" or "party") .. i)) then return short(nm) end
  end
  return nil
end
function N.DevOnline()
  if N.IAmDeveloper() then return true, N.Me() end
  local g = N.DevInGroup()
  if g then return true, g end
  return N.devSeen ~= nil and (C.Now() - N.devSeen) < N.ONLINE_HOLD, N.devName
end
N.On("O", function(from, f)
  if not N.IsDeveloper(from) then return end
  N.devSeen, N.devName = C.Now(), from

  N.devLook = { ver = f[2], standing = f[3] ~= "" and f[3] or "Unproven", level = tonumber(f[4]) or 1, recruits = tonumber(f[5]) or 0,
    bond = tonumber(f[6]), class = f[7] ~= "" and f[7] or nil }
  if not N.devShown then
    N.devShown = true
    C.Print("|cffffc54aKina (from the developer):|r I'm online now. Send me your bugs, ideas and requests: Help > Feedback, or /kina feedback.", true)
  end
  if C.Feedback and C.Feedback.OnDevOnline then C.Feedback.OnDevOnline(from) end
  if C.Refresh then C.Refresh() end
end)

function N.MyLook()


  local ring, rank, stars, bond = "Unproven", 1, 0, nil
  if C.Cos and C.Cos.Mine then ring, rank, stars, bond = C.Cos.Mine() end
  local _, cls; if UnitClass then _, cls = UnitClass("player") end
  return { standing = ring, level = rank, recruits = stars,
    bond = bond, class = cls, founder = true }
end

local function announce()
  if not (N.IAmDeveloper() and N.Enabled()) then return end
  local l = N.MyLook()
  local msg = string.format("O|%s|%s|%d|%d|%s|%s", tostring(C.Update and C.Update.Announced and C.Update.Announced() or C.version), l.standing, l.level, l.recruits,
    l.bond and tostring(math.floor(l.bond)) or "", l.class or "")
  N.Broadcast(msg)


  N.ToGroup(msg)

  if N.SendNoticeAgain then pcall(N.SendNoticeAgain) end
end
N.Announce = announce







N.NOTICE_MAX = 200
N.NOTICE_DEFAULT = 24 * 3600
function N.Notice()
  local n = C.db and C.db.devNotice
  if type(n) ~= "table" or type(n.text) ~= "string" or (tonumber(n.exp) or 0) <= C.Now() then return nil end
  return n
end
local function noticeText(s)
  s = tostring(s or ""):gsub("|", "/"):gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return s:sub(1, N.NOTICE_MAX)
end
N.NoticeText = noticeText
local function noticeMsg(n) return string.format("DN|%s|%d|%d|%s", n.id, n.t or 0, n.exp or 0, n.text or "") end
local function refreshNotice() if C.Widget and C.Widget.RefreshNotice then pcall(C.Widget.RefreshNotice) end end
function N.SendNotice(text, secs)
  if not N.IAmDeveloper() then return false end
  text = noticeText(text)
  if text == "" then return false end
  local now = C.Now()
  local n = { id = string.format("%x", now), text = text, t = now, exp = now + math.max(3600, math.min(7 * 86400, secs or N.NOTICE_DEFAULT)) }
  C.db.devNotice, C.db.devNoticeHidden = n, nil
  N.Broadcast(noticeMsg(n)); N.ToGroup(noticeMsg(n))
  refreshNotice()
  return true, n
end
function N.SendNoticeAgain()
  local n = N.Notice()
  if not (n and N.IAmDeveloper() and n.mine ~= false) then return end
  N.Broadcast(noticeMsg(n))
end
function N.ClearNotice()
  if not N.IAmDeveloper() then return false end
  local n = C.db.devNotice
  if type(n) ~= "table" or not n.id then return false end
  local off = { id = n.id, t = n.t, exp = 0, text = "" }
  N.Broadcast(noticeMsg(off)); N.ToGroup(noticeMsg(off))
  C.db.devNotice = nil
  refreshNotice()
  return true
end
N.On("DN", function(from, f)
  if not N.IsDeveloper(from) then return end
  local id, t, exp = f[2], tonumber(f[3]) or 0, tonumber(f[4]) or 0
  if not id or id == "" then return end
  local cur = C.db.devNotice
  if exp <= C.Now() then
    if type(cur) == "table" and cur.id == id then C.db.devNotice = nil; refreshNotice() end
    return
  end
  if type(cur) == "table" and (cur.id == id or (tonumber(cur.t) or 0) > t) then return end
  local text = noticeText(table.concat(f, "|", 5))
  if text == "" then return end
  C.db.devNotice = { id = id, text = text, t = t, exp = math.min(exp, C.Now() + 7 * 86400 + 600), mine = N.IAmDeveloper() or false }
  C.Print("|cffffb030From the Kina developer:|r " .. text)
  refreshNotice()
end)


local lastAnswer = 0
N.On("Q", function()
  if not N.IAmDeveloper() then return end
  if C.Now() - lastAnswer < 15 then return end
  lastAnswer = C.Now(); announce()
end)




N.PRESENCE_EVERY = 5 * 60
function N.Presence()
  if not (N.Enabled() and channelId()) then return end
  N.Broadcast("P|" .. tostring((C.Update and C.Update.Announced and C.Update.Announced()) or C.version))
  if C.NetPrices and C.NetPrices.Announce then pcall(C.NetPrices.Announce) end
end
N.On("P", function() end)
local function keepJoined()
  if N.Enabled() and not channelId() then N.Join() end
end


C.On("PLAYER_LOGIN", function()
  if not C.After then return end
  C.After(6, function() N.Join() end)
  C.After(12, announce)
  C.After(20, function() N.Presence() end)
end)
C.On("PLAYER_ENTERING_WORLD", function() if C.After then C.After(8, keepJoined) end end)
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(30, function() pcall(keepJoined) end)
  C_Timer.NewTicker(60, function() pcall(R.Tick) end)
  C_Timer.NewTicker(600, function() pcall(N.Retry) end)
  C_Timer.NewTicker(N.PRESENCE_EVERY, function() pcall(N.Presence) end)
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(N.ANNOUNCE_EVERY, function() pcall(announce) end) end

local lastGroupHello = 0
C.On("GROUP_ROSTER_UPDATE", function()
  if not N.IAmDeveloper() or C.Now() - lastGroupHello < 30 then return end
  lastGroupHello = C.Now()
  if C.After then C.After(3, function() pcall(announce) end) end
end)
C.On("CHANNEL_UI_UPDATE", function() if channelId() then hideFromChat() end end)





local badge
local function buildBadge()
  local u = C.ui
  if not (u and u.frame and u.nameplate) then return nil end
  local b = CreateFrame("Button", nil, u.frame)
  b:SetSize(52, 52); b:SetPoint("RIGHT", u.nameplate, "LEFT", -6, 4)
  b:SetFrameLevel((u.frame:GetFrameLevel() or 1) + 50)
  b.box = CreateFrame("Frame", nil, b); b.box:SetAllPoints()
  b.portrait = b.box:CreateTexture(nil, "ARTWORK")
  if C.Cos and C.Cos.Portrait then
    local ok, o = pcall(C.Cos.Portrait, b.box, b.portrait, {})
    if ok then b.cos = o end
  end
  b.blip = b:CreateTexture(nil, "OVERLAY", nil, 7); b.blip:SetSize(12, 12); b.blip:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
  b.blip:SetTexture("Interface\\COMMON\\Indicator-Green")
  b.ring = b:CreateTexture(nil, "OVERLAY", nil, 6); b.ring:SetSize(16, 16); b.ring:SetPoint("CENTER", b.blip, "CENTER")
  b.ring:SetColorTexture(0, 0, 0, 0)
  b.label = b:CreateFontString(nil, "OVERLAY"); b.label:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE"); b.label:SetPoint("TOP", b, "BOTTOM", 0, 2)
  b.label:SetText("|cff3fd03fdev online|r")
  b:SetScript("OnClick", function()
    if C.Feedback and C.Feedback.OpenPopup then C.Feedback.OpenPopup() end
  end)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    local _, name = N.DevOnline()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("|cff3fd03fKina developer online|r")
    GameTooltip:AddLine(name or "", 1, 0.82, 0.3)
    GameTooltip:AddLine("Click to send bugs, ideas and requests (Help > Feedback).", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:Hide()
  return b
end





local function bubble(b)
  if b.bub then return b.bub end
  local f = CreateFrame("Frame", nil, b); f:SetSize(26, 26); f:SetPoint("CENTER", b, "TOPRIGHT", -4, -4)
  f:SetFrameLevel(b:GetFrameLevel() + 20)
  local glow = f:CreateTexture(nil, "BACKGROUND"); glow:SetPoint("CENTER"); glow:SetSize(52, 52)
  glow:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\fx_round"); glow:SetBlendMode("ADD"); glow:SetVertexColor(1, 0.15, 0.1, 0.8)
  local disc = f:CreateTexture(nil, "ARTWORK"); disc:SetAllPoints()
  disc:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\fx_disc"); disc:SetVertexColor(0.85, 0.05, 0.05, 1)
  if not disc:GetTexture() then disc:SetColorTexture(0.85, 0.05, 0.05, 1) end
  f.n = f:CreateFontString(nil, "OVERLAY"); f.n:SetFont(STANDARD_TEXT_FONT, 15, "THICKOUTLINE"); f.n:SetPoint("CENTER", 0, 0)
  local t = 0
  C.GuardScript(f, "OnUpdate", "Net:846", function(_, dt) t = t + dt; glow:SetAlpha(0.45 + 0.55 * math.abs(math.sin(t * math.pi))) end)
  b.bub = f
  return f
end
function N.UpdateBadge()
  local on = N.DevOnline()
  local unread = (C.Feedback and C.Feedback.Unread and C.Feedback.Unread()) or 0
  if (not on and unread == 0) or not N.Enabled() then if badge then badge:Hide() end; return end
  badge = badge or buildBadge()
  if not badge then return end
  local bb = bubble(badge)
  bb.n:SetText(unread > 9 and "9+" or tostring(unread)); bb:SetShown(unread > 0)
  badge.blip:SetShown(on and true or false)
  badge.label:SetText(on and (N.IAmDeveloper() and (unread > 0 and "|cffff5040feedback waiting|r" or "|cff3fd03fyou're online|r")
    or (unread > 0 and "|cffff5040answer waiting|r" or "|cff3fd03fdev online|r")) or "|cffff5040answer waiting|r")
  local look = N.IAmDeveloper() and N.MyLook() or N.devLook or {}
  if badge.cos and C.Cos.UpdatePortrait then
    pcall(C.Cos.UpdatePortrait, badge.cos, look.standing or "Unproven", look.level or 1, look.recruits or 0)
    if C.Cos.SetBond then pcall(C.Cos.SetBond, badge.cos, look.bond) end
    if C.Cos.SetFounder then pcall(C.Cos.SetFounder, badge.cos, true) end
  end

  if N.IAmDeveloper() and SetPortraitTexture then
    if C.Profile and C.Profile.ClearCrest then pcall(C.Profile.ClearCrest, badge.portrait) end
    pcall(SetPortraitTexture, badge.portrait, "player")
  elseif look.class and C.Profile and C.Profile.ClassIcon then pcall(C.Profile.ClassIcon, badge.portrait, look.class)
  else badge.portrait:SetTexture("Interface\\AddOns\\Kina\\Media\\KinaLogo") end
  badge:Show()
end
function N.badgeShown() return badge ~= nil and badge:IsShown() end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(3, function() pcall(N.UpdateBadge) end) end














N.POST_KEEP = 14 * 86400
N.POST_MAX = 300
N.POST_KINDS = { F = true, K = true, H = true, R = true }
local function posts()
  local d = C.db
  if not d then return {} end
  if type(d.posts) ~= "table" then d.posts = {} end
  return d.posts
end
N.Posts = posts
local doneIds = {}
local function postId()
  local s = ""
  for _ = 1, 8 do local r = math.random(0, 35); s = s .. string.sub("0123456789abcdefghijklmnopqrstuvwxyz", r + 1, r + 1) end
  return s
end
local function forMe(to)
  if to == "@dev" then return N.IAmDeveloper() end
  local t = short(to):lower()
  return t == N.Me():lower() or (N.meFull and t == N.meFull:lower()) or t:match("^(%S+)") == N.Me():lower()
end
local function isFor(to, name)
  if to == "@dev" then return N.IsDeveloper(name) end
  local a, b = short(to):lower(), short(name):lower()
  return a == b or a:match("^(%S+)") == b:match("^(%S+)")
end
local function trim()
  local P, n, oldK, oldT = posts(), 0, nil, nil
  for k, p in pairs(P) do
    if C.Now() - (p.t or 0) > N.POST_KEEP then P[k] = nil
    else n = n + 1; if not oldT or (p.t or 0) < oldT then oldK, oldT = k, p.t or 0 end end
  end
  if n > N.POST_MAX and oldK then P[oldK] = nil end
end


function N.Post(to, note, id)
  if not (N.Enabled() and to and note) then return nil end
  local kind = note:match("^([^|]+)")
  if not N.POST_KINDS[kind or ""] then return nil end
  id = id or postId()
  local msg = string.format("X|%s|%s|%s|%s", id, to, N.MeFull and N.MeFull() or N.Me(), note)
  if #msg > 255 then return nil end
  local P = posts()
  P[id] = P[id] or { to = to, origin = N.MeFull and N.MeFull() or N.Me(), note = note, t = C.Now(), mine = true }
  P[id].sentAt = C.Now()
  N.BroadcastBulk(msg)
  trim()
  return id
end






local lastHand = {}
local function handOver(name)
  if not name or name == "" then return end
  local k = short(name):lower()
  if lastHand[k] and C.Now() - lastHand[k] < 60 then return end
  lastHand[k] = C.Now()
  for id, p in pairs(posts()) do
    if isFor(p.to, name) and (not p.handedAt or C.Now() - p.handedAt > 300) and (not p.heardAt or C.Now() - p.heardAt > 300) then
      local wait = math.random(2, 15)
      local function go()
        local q = posts()[id]
        if not q or (q.heardAt and C.Now() - q.heardAt < 20) then return end
        local msg = string.format("X|%s|%s|%s|%s", id, q.to, q.origin, q.note)
        if #msg <= 255 then q.handedAt = C.Now(); N.BroadcastBulk(msg); N.TellGroup(name, msg) end
      end
      if C.After then C.After(wait, go) else go() end
    end
  end
end
N.HandOver = handOver
N.On("X", function(from, f, raw, how)
  local id, to, origin = f[2], f[3], f[4]
  if not (id and to and origin) or doneIds[id] then return end
  local note = raw:match("^X|[^|]*|[^|]*|[^|]*|(.*)$")
  if not note or note == "" then return end
  local kind = note:match("^([^|]+)")
  if not N.POST_KINDS[kind or ""] then return end
  if forMe(to) then
    doneIds[id] = true
    posts()[id] = nil

    dispatch(origin, note, "POST")
    N.Broadcast("XA|" .. id)
    if how == "WHISPER" then N.Tell(from, "XA|" .. id) end
    return
  end

  local P = posts()
  if P[id] then P[id].heardAt = C.Now(); return end
  if short(origin):lower() == N.Me():lower() then return end
  P[id] = { to = to, origin = origin, note = note, t = C.Now(), heardAt = C.Now() }; trim()
end)
N.On("XA", function(_, f)
  local id = f[2]
  if not id then return end
  doneIds[id] = true
  local p = posts()[id]
  posts()[id] = nil
  if p and p.mine and C.Feedback and C.Feedback.PostDelivered then pcall(C.Feedback.PostDelivered, id) end
end)

do
  local real = dispatch
  dispatch = function(from, msg, how)
    real(from, msg, how)
    if how ~= "POST" and from and from ~= "" then pcall(handOver, from) end
  end
  N.Dispatch = dispatch
end

if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(300, function()
  for id, p in pairs(posts()) do
    if p.mine and C.Now() - (p.sentAt or 0) > 1800 then
      p.sentAt = C.Now()
      local msg = string.format("X|%s|%s|%s|%s", id, p.to, p.origin, p.note)
      if #msg <= 255 then N.BroadcastBulk(msg) end
    end
  end
end) end
