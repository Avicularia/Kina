-- Kina 2.0.20: the Leaderboard (Taylor, Nov 23: "it should list everyone that everyone else
-- has seen ever, and the last stats they saw it at. That should propagate the data pretty
-- nicely." Trust: yes, opt out: yes, ranking: yes).
--
-- Every Kina keeps a book of every Kina player it has heard of, with their season numbers
-- (Renown, best gold per hour, gold farmed) and when those numbers were true. It learns
-- them three ways:
--   * a player's own Kina says them on the Kina network (LB, every 10 minutes): direct
--   * group and guild hellos (Share.lua) carry the same numbers: direct
--   * other Kinas pass on what they know (LD, a few entries every 10 minutes): relayed,
--     marked "via <who told us>"
-- The newest numbers for a player always win. Anyone with data sharing off says so (o=1),
-- which hides them everywhere it spreads.
local _, C = ...
local B = {}
C.Board = B

local SEASON_TAG = function() return (C.Season and C.Season.id) or "S1" end
local DIG = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  n = math.floor(tonumber(n) or 0)
  if n <= 0 then return "0" end
  local s = ""
  while n > 0 do local r = n % 36; s = DIG:sub(r + 1, r + 1) .. s; n = math.floor(n / 36) end
  return s
end
local function n36(s, max)
  local v = s and s ~= "" and tonumber(s, 36)
  if not v or v < 0 or v ~= v then return nil end
  if max and v > max then return nil end
  return v
end
B._b36, B._n36 = b36, n36

-- sane limits: anything past these is a broken or made-up report and is ignored
local MAX_RENOWN = 5000000
local MAX_GPH = 10000 * 10000   -- copper an hour (10,000 gold an hour)
local MAX_GOLD = 100000000      -- gold farmed, in hundredths of a gold (1,000,000 gold)
local MAX_BOOK = 1000
-- 2.1.14 (Taylor: "leaderboard packages might need to be sent more regularly"): twice as
-- often, the freshest numbers first, your own right after a farm ends, and opening the
-- Leaderboard asks the network for anything newer
local SEND_EVERY = 300          -- your own numbers, every 5 minutes
local GOSSIP_EVERY = 300        -- what you know of others, every 5 minutes
local GOSSIP_PER = 6            -- entries per message
local GOSSIP_MSGS = 4           -- messages per round

local function first(n)
  n = tostring(n or ""):match("^([^%-%s]+)") or ""
  return n
end
local function key(n) return first(n):lower() end
-- a real character name: letters only (accents allowed), 2 to 12 characters
local function okName(n)
  n = first(n)
  if #n < 2 or #n > 24 then return false end
  return not n:find("[%d%p%s]")
end
B.OkName = okName

function B.Book()
  local d = C.db
  if type(d.board) ~= "table" then d.board = {} end
  return d.board
end

local function me() return first(UnitName and UnitName("player")) end

-- 2.5.0 (Taylor: "allow people to designate the character they want to be visible on the
-- leader boards. Some are worried people might report their names and want those characters to
-- be anonymous"). C.db.boardAs (account-wide): nil = each character as itself (as before); a
-- character name = always shown as that character; "anon" = off the Leaderboard entirely
-- (Taylor, Dec 8: "if they choose anonymous, they are removed from the leaderboards while
-- anonymous"). Either private choice also hides your other characters, your guild and the
-- "same account" list.
local LETTERS = "abcdefghijklmnopqrstuvwxyz"
function B.Alias()
  -- stable for this account, letters only: "Anonkqzp"
  local uid = tostring((C.Share and C.Share.UID and C.Share.UID()) or (C.db and C.db.uid) or me())
  local h = 5381
  for i = 1, #uid do h = (h * 33 + uid:byte(i)) % 4294967296 end
  local suf = ""
  for _ = 1, 4 do local r = h % 26; suf = suf .. LETTERS:sub(r + 1, r + 1); h = math.floor(h / 26) end
  return "Anon" .. suf
end
function B.ShowAs()
  local v = C.db and C.db.boardAs
  if v == "anon" then return "anon" end
  if type(v) == "string" and v ~= "" and C.IsMyChar and C.IsMyChar(v) then return v end
  return nil
end
-- the name your numbers go out under, and the privacy mark (1 = chosen character, 2 = anonymous)
function B.DisplayName()
  local v = B.ShowAs()
  if v == "anon" then return me(), 2 end
  if v then return first(v):sub(1, 1):upper() .. first(v):sub(2), 1 end
  return me(), nil
end
function B.Private() return B.ShowAs() ~= nil end
-- how a row's name reads
function B.Shown(x) return x and x.n end

-- my own numbers, now
function B.Mine()
  local P = C.Progress
  if not (P and P.State) then return nil end
  local st = P.State()
  local gph = (P.BestGph and P.BestGph() or 0) * 10000
  local _, cls = UnitClass and UnitClass("player")
  local n, priv = B.DisplayName()
  local pets
  if C.Pets and C.Pets.Count then local ok, h = pcall(C.Pets.Count); if ok then pets = h end end
  local px
  if C.Pets and C.Pets.XP then local ok, x = pcall(C.Pets.XP); if ok and tonumber(x) then px = math.floor(x / 100) * 100 end end
  return { n = n, r = math.floor(st.renown or 0), g = math.floor(gph), f = math.floor((st.gold or 0) * 100),
    pt = pets, px = px, t = C.Now(), v = C.version, c = (priv ~= 2) and cls or nil, p = priv,
    o = (priv == 2 or (C.ShareData and not C.ShareData())) and 1 or nil }
end

-- one report into the book; via = who told us (nil = the player's own Kina). Newest wins,
-- and a report as new as the one we have only replaces it when it comes first-hand.
function B.Note(e, via)
  if type(e) ~= "table" or not okName(e.n) then return false end
  -- hidden (p = 2): off the Leaderboard, whatever else the report says
  if tonumber(e.p) == 2 then e.o = 1 end
  local k = key(e.n)
  local r, g, f, t = tonumber(e.r), tonumber(e.g), tonumber(e.f), tonumber(e.t)
  if not (r and g and f and t) then return false end
  if r < 0 or r > MAX_RENOWN or g < 0 or g > MAX_GPH or f < 0 or f > MAX_GOLD then return false end
  -- 2.2.3: a report about one of your own characters: if the network knows more Renown
  -- than this save has, this save is the older one (B.RestoreMine)
  if k == key(me()) or k == key((B.DisplayName())) or (C.IsMyChar and C.IsMyChar(e.n)) then pcall(B.RestoreMine, r, f); return false end
  if t > C.Now() + 600 then t = C.Now() end -- (a clock running ahead)
  local book = B.Book()
  local have = book[k]
  if have then
    -- 2.2.3 (Taylor: "Renown never decreases so that's an easy way to tell which save is
    -- the older one"): a lower Renown in the same season comes from an older save (two PCs
    -- sharing one synced folder, a restored backup): it never replaces the higher one
    if (have.s or "S1") == SEASON_TAG() and r < (have.r or 0) then return false end
    if t < (have.t or 0) then return false end
    if t == (have.t or 0) and (via or not have.via) then return false end
  end
  local x = have or {}
  x.n = first(e.n):sub(1, 1):upper() .. first(e.n):sub(2)
  x.r, x.g, x.f, x.t = math.floor(r), math.floor(g), math.floor(f), math.floor(t)
  x.s = SEASON_TAG()
  x.via = via and first(via) or nil
  x.o = (e.o == 1 or e.o == "1" or e.o == true) and 1 or nil
  x.p = (tonumber(e.p) == 1 or tonumber(e.p) == 2) and tonumber(e.p) or nil
  -- 2.1.3: no gold per hour from their Kina (older than 2.0.13); a report that has one
  -- clears it
  if e.ng then x.ng = 1 elseif g > 0 then x.ng = nil end
  if e.v and tostring(e.v):match("^%d+%.%d+") then x.v = tostring(e.v):sub(1, 12) end
  if x.p == 2 then x.c = nil elseif e.c and tostring(e.c):match("^%u+$") then x.c = tostring(e.c) end
  -- 2.5.40: the title they chose (first-hand only; a known title key, or none)
  if not via then x.ti = (e.ti and C.TitleText and C.TitleText(e.ti)) and tostring(e.ti) or nil end
  if not via and tonumber(e.pt) then x.pt = math.floor(tonumber(e.pt)) end
  if not via and tonumber(e.px) then x.px = math.floor(tonumber(e.px)) end
  x.h = C.Now() -- when we last heard anything about them
  book[k] = x
  B.Trim()
  return true
end

-- 2.2.3: your own numbers, heard back from the network. Renown only ever goes up, so when
-- the network has seen more than this save holds, this save is an older copy (the other
-- PC saved after it, or a backup came back): take the higher numbers back and say so.
function B.RestoreMine(r, f)
  local P = C.Progress
  if not (P and P.State) then return false end
  local st = P.State()
  r = math.floor(tonumber(r) or 0)
  if r <= math.floor(st.renown or 0) then return false end
  local was = math.floor(st.renown or 0)
  st.renown = r
  if (st.xp or 0) < r then st.xp = r end
  local g = (tonumber(f) or 0) / 100
  if g > (st.gold or 0) then st.gold = g end
  if C.Print then
    C.Print(string.format("|cffffc54aRenown restored:|r %d -> %d. Another Kina had your newer numbers; this save was an older copy (two PCs sharing one saved-data folder can do this).", was, r))
  end
  if type(C.Log) == "function" then pcall(C.Log, "renown", "restored", was, r) end
  if C.After then C.After(5, function() pcall(B.SendMine) end) end
  return true
end

function B.Trim()
  local book = B.Book()
  local n, oldest, ok = 0, nil, nil
  for k, x in pairs(book) do
    n = n + 1
    if not oldest or (x.t or 0) < oldest then oldest, ok = x.t or 0, k end
  end
  if n > MAX_BOOK and ok then book[ok] = nil end
end

------------------------------------------------------------------ the wire
local function entryOut(x)
  local s = table.concat({ first(x.n), b36(x.r), b36(x.g), b36(x.f), b36(x.t), x.o and "1" or "" }, ",")
  if x.p then s = s .. "," .. tostring(x.p) end -- (2.5.0: private; older Kinas read the first six)
  return s
end
local function entryIn(s)
  local n, r, g, f, t, o, p = s:match("^([^,]+),(%w+),(%w+),(%w+),(%w+),?(%w*),?([12]?)$")
  if not n then return nil end
  return { n = n, r = n36(r), g = n36(g), f = n36(f), t = n36(t), o = (o == "1") and 1 or nil, p = tonumber(p) }
end
B._entryOut, B._entryIn = entryOut, entryIn

-- your own numbers on the network
function B.SendMine()
  local N = C.Net
  if not (N and N.Broadcast and N.Enabled and N.Enabled()) then return end
  local m = B.Mine()
  if not m then return end
  N.Broadcast(table.concat({ "LB", SEASON_TAG(), entryOut(m), tostring(C.version or ""), m.c or "", (m.p ~= 2 and C.ChosenTitleKey and C.ChosenTitleKey()) or "", m.pt and b36(m.pt) or "",
    m.px and b36(m.px) or "" }, "|"))
  -- private: every other character of yours is hidden everywhere (a newer report, marked hidden).
  -- This character's own (LB: only it can speak for itself), the rest passed on (LD)
  if m.p then
    local hide = {}
    for k in pairs(C.db.chars or {}) do
      local nm = first(k)
      if okName(nm) and key(nm) ~= key(m.n) then hide[key(nm)] = nm end
    end
    hide[key(me())] = me()
    hide[key(m.n)] = nil
    local mine = key(me())
    if hide[mine] then
      local h = { n = me(), r = m.r, g = m.g, f = m.f, t = m.t, o = 1 }
      N.Broadcast(table.concat({ "LB", SEASON_TAG(), entryOut(h), tostring(C.version or ""), "" }, "|"))
      hide[mine] = nil
    end
    local parts = {}
    for _, nm in pairs(hide) do parts[#parts + 1] = entryOut({ n = nm, r = m.r, g = m.g, f = m.f, t = m.t, o = 1 }) end
    local msg = "LD|" .. SEASON_TAG() .. "|"
    local cnt = 0
    for _, pt in ipairs(parts) do
      if #msg + #pt + 1 > 250 then N.Broadcast(msg); msg, cnt = "LD|" .. SEASON_TAG() .. "|", 0 end
      msg = msg .. (cnt > 0 and ";" or "") .. pt; cnt = cnt + 1
    end
    if cnt > 0 then N.Broadcast(msg) end
  end
end

-- what you know of others: the ones passed on longest ago first, so the whole book goes
-- round in turn
local gossipAt = {}
function B.Gossip()
  local N = C.Net
  if not (N and N.BroadcastBulk and N.Enabled and N.Enabled()) then return end
  local list = {}
  for k, x in pairs(B.Book()) do
    if type(x) == "table" and x.t and C.Now() - x.t < 60 * 86400 then list[#list + 1] = { k = k, x = x } end
  end
  -- not passed on in the last half hour first; among those, the freshest numbers first
  table.sort(list, function(a, b)
    local ra, rb = C.Now() - (gossipAt[a.k] or 0) > 1800, C.Now() - (gossipAt[b.k] or 0) > 1800
    if ra ~= rb then return ra end
    return (a.x.t or 0) > (b.x.t or 0)
  end)
  local i = 1
  for _ = 1, GOSSIP_MSGS do
    local parts = {}
    local msg = "LD|" .. SEASON_TAG() .. "|"
    while list[i] and #parts < GOSSIP_PER do
      local p = entryOut(list[i].x)
      if #msg + #p + 1 > 250 then break end
      parts[#parts + 1] = p; msg = msg .. (#parts > 1 and ";" or "") .. p
      gossipAt[list[i].k] = C.Now()
      i = i + 1
    end
    if #parts == 0 then break end
    N.BroadcastBulk(msg)
  end
end

-- LR|since: "anything newer than this?": each Kina answers with its own numbers if they're
-- newer, after a random few seconds, at most once every 2 minutes
local lastAnswer, lastAsk = 0, 0
function B.Ask()
  local N = C.Net
  if not (N and N.Broadcast and N.Enabled and N.Enabled()) then return false end
  if C.Now() - lastAsk < 120 then return false end
  lastAsk = C.Now()
  N.Broadcast("LR|" .. SEASON_TAG() .. "|" .. b36(math.max(0, C.Now() - 3600)))
  return true
end
local function onLR(from, f)
  if f[2] ~= SEASON_TAG() or C.Now() - lastAnswer < 120 then return end
  lastAnswer = C.Now()
  if C.After then C.After(math.random(1, 8), function() pcall(B.SendMine) end) else pcall(B.SendMine) end
end
B._onLR = onLR
local function onLB(from, f)
  if f[2] ~= SEASON_TAG() then return end
  local e = entryIn(f[3] or "")
  -- (your own numbers only: no speaking for others; 2.5.0: a private row, chosen character or
  -- anonymous, comes from whichever of that player's characters is online)
  if not e or (key(e.n) ~= key(from) and not e.p) then return end
  -- adversarial review: a "chosen character" row (p=1) from another character is refused when
  -- Kina knows the two are on different accounts (someone speaking for a stranger)
  if e.p == 1 and key(e.n) ~= key(from) then
    local a1, a2 = B.AccountOf and B.AccountOf(e.n), B.AccountOf and B.AccountOf(from)
    if a1 and a2 and a1 ~= a2 then return end
  end
  -- (hidden, p = 2: only a player's own character can hide itself)
  if e.p == 2 and key(e.n) ~= key(from) then return end
  e.v, e.c = f[4], f[5]
  if f[6] and f[6] ~= "" then e.ti = f[6] end
  -- 2.5.49 (Taylor: "add pets as a filter and column on the leaderboards"): how many pets they have
  if f[7] and f[7] ~= "" then local pt = n36(f[7]); if pt and pt >= 0 and pt <= 999 then e.pt = pt end end
  -- 2.5.53: Scarlet track (pet) XP, so next season's goals can come from how far players got
  if f[8] and f[8] ~= "" then local px = n36(f[8]); if px and px >= 0 and px <= 1000000 and px % 100 == 0 then e.px = px end end
  B.Note(e, nil)
end
B._onLB = onLB
local function onLD(from, f)
  if f[2] ~= SEASON_TAG() then return end
  for part in tostring(f[3] or ""):gmatch("[^;]+") do
    local e = entryIn(part)
    -- someone's own numbers come first-hand (LB); passed-on reports never speak for the teller
    if e and key(e.n) ~= key(from) then B.Note(e, from) end
  end
end

-- (group and guild hellos feed the book too: Share.lua calls B.Note with what they carry)

------------------------------------------------------------------ reading it
-- everyone, ranked: { n, r, g, f, t, via, rank, me } (with you in it); opted-out hidden
B.ACTIVE_DAYS = 7
function B.Ranked(by)
  local out = {}
  -- (copies: what's added below for the page stays out of your saved data)
  -- 2.5.39 (Taylor: "after 7 days of inactivity on the kina network, you fall off the
  -- leaderboards"): only players whose own Kina was heard from in the last 7 days
  local cutoff = C.Now() - B.ACTIVE_DAYS * 86400
  for _, x in pairs(B.Book()) do
    if type(x) == "table" and not x.o and (tonumber(x.t) or 0) >= cutoff then
      local c = {}; for k2, v in pairs(x) do c[k2] = v end
      out[#out + 1] = c
    end
  end
  local m = B.Mine()
  if m and not m.o then m.me = true; m.via = nil; out[#out + 1] = m end
  -- 2.1.14: one row per account (its characters share one Kina's numbers): the newest
  -- report stands for the account, the rest are listed as its characters
  local byAcct, merged = {}, {}
  for _, x in ipairs(out) do
    local acct = (not x.p) and B.AccountOf(x.n, x.me) or nil
    x.acct = acct
    if acct then
      local m = byAcct[acct]
      if not m then byAcct[acct] = x; merged[#merged + 1] = x
      elseif x.me or (not m.me and (x.t or 0) > (m.t or 0)) then
        byAcct[acct] = x
        for i, y in ipairs(merged) do if y == m then merged[i] = x end end
      end
    else merged[#merged + 1] = x end
  end
  out = merged
  local idx = B.LinkIndex()
  for _, x in ipairs(out) do
    if x.p then x.chars, x.gu = {}, nil
    else
      x.chars = B.CharsOfAccount(x.acct, x.n, idx)
      x.gu = B.GuildOfAccount(x.chars)
    end
  end
  local field = by or "r"
  table.sort(out, function(a, b)
    if (a[field] or 0) ~= (b[field] or 0) then return (a[field] or 0) > (b[field] or 0) end
    return tostring(a.n) < tostring(b.n)
  end)
  for i, x in ipairs(out) do x.rank = i end
  return out
end
-- their season numbers, for a profile page when no hello has come from them
function B.SeasonOf(name)
  local x = B.Book()[key(name)]
  if not x or x.o then return nil end
  return { renown = x.r or 0, gph = (x.g or 0) / 10000, gold = (x.f or 0) / 100, t = x.t, via = x.via }
end
function B.Ago(t)
  local s = math.max(0, C.Now() - (t or 0))
  if s < 120 then return "now" end
  if s < 3600 then return math.floor(s / 60) .. " min ago" end
  if s < 86400 then return math.floor(s / 3600) .. " h ago" end
  return math.floor(s / 86400) .. " d ago"
end

------------------------------------------------------------------ accounts and guilds
-- 2.1.14 (Taylor: "I want to know which characters are on the same account, which guild
-- they are in ... and on their profile I want their characters listed"). Every Kina says
-- which account each of its characters is on and their guild (LK, with its numbers every
-- 10 minutes, and passed on like the numbers). Group and guild hellos link too. The
-- Leaderboard shows one row per account; the profile lists the account's characters.
local function links()
  local d = C.db
  if type(d.boardLinks) ~= "table" then d.boardLinks = {} end
  return d.boardLinks
end
B.Links = links
local MAX_LINKS = 2000
local function cleanGuild(g) return (tostring(g or ""):gsub("[|;,]", ""):sub(1, 32)) end
local function capName(n) n = first(n); return n:sub(1, 1):upper() .. n:sub(2) end

-- what we know of one character: account, guild ("" = none), class, level. A report from
-- the character's own Kina (firsthand) always counts; a passed-on one only fills gaps or
-- replaces an older passed-on one.
function B.Link(name, acct, guild, cls, lvl, firsthand)
  if not okName(name) then return false end
  acct = acct and tostring(acct):match("^%x+$") and tostring(acct):sub(1, 16) or nil
  local L = links()
  local k = key(name)
  local x = L[k]
  if x and x.fh and not firsthand then
    if acct and not x.a then x.a = acct end
    return false
  end
  x = x or {}
  x.n = capName(name)
  if acct then x.a = acct end
  if guild ~= nil then local g = cleanGuild(guild); x.gu = g end
  if cls and tostring(cls):match("^%u+$") then x.c = tostring(cls) end
  lvl = tonumber(lvl); if lvl and lvl >= 1 and lvl <= 100 then x.l = math.floor(lvl) end
  if firsthand then x.fh = true end
  x.t = C.Now()
  L[k] = x
  -- keep the book a sane size: the longest-unheard go first
  local n, oldK, oldT = 0, nil, nil
  for kk, v in pairs(L) do n = n + 1; if not oldT or (v.t or 0) < oldT then oldK, oldT = kk, v.t or 0 end end
  if n > MAX_LINKS and oldK then L[oldK] = nil end
  return true
end
function B.LinkOf(name) return name and links()[key(name)] end
local function myUid() return C.Share and C.Share.UID and C.Share.UID() or nil end
function B.MyGuild()
  local ok, g = pcall(function() return GetGuildInfo and GetGuildInfo("player") end)
  return ok and g or ""
end
-- the account a name is on (yours for your own characters)
function B.AccountOf(name, me)
  if me or (C.IsMyChar and C.IsMyChar(name)) then return myUid() end
  local x = B.LinkOf(name)
  if x and x.a then return x.a end
  local S = C.Share
  return S and S.UIDOf and S.UIDOf(name) or nil
end
-- every character we know on an account: { n, c, l, gu }, newest heard first
-- (index: links grouped by account, built once for a whole page)
function B.LinkIndex()
  local idx = {}
  for _, x in pairs(links()) do if x.a then local t = idx[x.a]; if not t then t = {}; idx[x.a] = t end; t[#t + 1] = x end end
  return idx
end
function B.CharsOfAccount(acct, also, index)
  local out, seen = {}, {}
  local function add(n, c, l, gu, t)
    if not okName(n) then return end
    local k = key(n)
    local row = seen[k]
    if not row then row = { n = capName(n), t = 0 }; seen[k] = row; out[#out + 1] = row end
    row.c = row.c or c; row.l = row.l or l
    if gu ~= nil and row.gu == nil then row.gu = gu end
    if (t or 0) > row.t then row.t = t or 0 end
  end
  if acct then
    if index then for _, x in ipairs(index[acct] or {}) do add(x.n, x.c, x.l, x.gu, x.t) end
    else for _, x in pairs(links()) do if x.a == acct then add(x.n, x.c, x.l, x.gu, x.t) end end end
    local S = C.Share
    local a = S and C.db.share and C.db.share.authors and C.db.share.authors[acct]
    for k, ch in pairs(type(a and a.chars) == "table" and a.chars or {}) do add(k, ch.class, ch.level, nil, ch.t) end
    if acct == myUid() then
      for k, ch in pairs(C.db.chars or {}) do
        add(tostring(k):match("^([^%-]+)"), ch.class, ch.level, nil, ch.seen or ch.t)
      end
      local _, cls = UnitClass and UnitClass("player")
      add(me(), cls, UnitLevel and UnitLevel("player"), B.MyGuild(), C.Now())
    end
  end
  if also then add(also) end
  table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.n < b.n end)
  return out
end
-- the guild to show for an account: its newest character's
function B.GuildOfAccount(chars)
  for _, c in ipairs(chars or {}) do if c.gu and c.gu ~= "" then return c.gu end end
  return nil
end

local function linkOut(x)
  return table.concat({ first(x.n), x.a or "", cleanGuild(x.gu), x.c or "", x.l and tostring(x.l) or "" }, ",")
end
local function linkIn(s)
  local n, a, gu, c, l = s:match("^([^,]+),(%x*),([^,]*),(%u*),(%d*)$")
  if not n then return nil end
  return n, a ~= "" and a or nil, gu, c ~= "" and c or nil, tonumber(l)
end
B._linkOut, B._linkIn = linkOut, linkIn
function B.MyLinkEntry()
  local _, cls = UnitClass and UnitClass("player")
  return { n = me(), a = myUid(), gu = B.MyGuild(), c = cls, l = UnitLevel and UnitLevel("player") }
end
-- 2.2.1 (QA, Dec 4: Taylor wants the channel kept open for AH scans and mob data): who's on which
-- account and guild almost never changes, but 2.2.0 said it every 5 minutes (LK) and passed others'
-- along every 5 minutes (LJ): half of all new traffic. Now: your own at login and when your guild or
-- level changes, else every 30 minutes; others' every 30 minutes; both at the lowest priority.
B.LINK_EVERY = 1800
local lastLink, lastLinkMsg, lastLinkGossip = 0, nil, 0
function B.SendLink(force)
  local N = C.Net
  if not (N and N.BroadcastBulk and N.Enabled and N.Enabled()) then return end
  if C.ShareData and not C.ShareData() then return end -- (sharing off: not even this)
  if B.Private() then return end -- (2.5.0: private: which characters are yours stays yours)
  local m = B.MyLinkEntry()
  if not (m.a and okName(m.n)) then return end
  local msg = "LK|" .. linkOut(m)
  if not force and msg == lastLinkMsg and C.Now() - lastLink < B.LINK_EVERY then return end
  lastLink, lastLinkMsg = C.Now(), msg
  N.BroadcastBulk(msg)
end
local linkGossipAt = {}
function B.GossipLinks(force)
  local N = C.Net
  if not (N and N.BroadcastBulk and N.Enabled and N.Enabled()) then return end
  if not force and C.Now() - lastLinkGossip < B.LINK_EVERY then return end
  lastLinkGossip = C.Now()
  local list = {}
  for k, x in pairs(links()) do
    if x.a and C.Now() - (x.t or 0) < 60 * 86400 and not (B.Private() and C.IsMyChar and C.IsMyChar(x.n)) then list[#list + 1] = { k = k, x = x } end
  end
  table.sort(list, function(a, b) return (linkGossipAt[a.k] or 0) < (linkGossipAt[b.k] or 0) end)
  local i = 1
  for _ = 1, 2 do
    local parts, msg = 0, "LJ|"
    while list[i] do
      local p = linkOut(list[i].x)
      if #msg + #p + 1 > 250 then break end
      msg = msg .. (parts > 0 and ";" or "") .. p; parts = parts + 1
      linkGossipAt[list[i].k] = C.Now()
      i = i + 1
    end
    if parts == 0 then break end
    N.BroadcastBulk(msg)
  end
end
local function onLK(from, f)
  local n, a, gu, c, l = linkIn(f[2] or "")
  if not n or key(n) ~= key(from) then return end -- (only your own characters, firsthand)
  B.Link(n, a, gu, c, l, true)
end
local function onLJ(from, f)
  for part in tostring(f[2] or ""):gmatch("[^;]+") do
    local n, a, gu, c, l = linkIn(part)
    if n and key(n) ~= key(from) and not (C.IsMyChar and C.IsMyChar(n)) then B.Link(n, a, gu, c, l, false) end
  end
end

------------------------------------------------------------------ start
local function start()
  local N = C.Net
  if not (N and N.On) then return end
  N.On("LB", onLB)
  N.On("LD", onLD)
  N.On("LK", onLK)
  N.On("LR", onLR)
  N.On("LJ", onLJ)
  if C.After then
    C.After(45, function() pcall(B.SendMine); pcall(B.SendLink) end)
    C.After(330, function() pcall(B.Gossip) end)
    C.After(390, function() pcall(B.GossipLinks) end)
  end
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(SEND_EVERY, function() pcall(B.SendMine); pcall(B.SendLink) end)
    C_Timer.NewTicker(GOSSIP_EVERY, function() pcall(B.Gossip); if C.After then C.After(60, function() pcall(B.GossipLinks) end) end end)
  end
end
start()
-- a farm just ended: your numbers moved, say them
local origEnded = C.FarmEnded
C.FarmEnded = function(s, ...)
  if origEnded then pcall(origEnded, s, ...) end
  if C.After then C.After(20, function() pcall(B.SendMine) end) end
end
