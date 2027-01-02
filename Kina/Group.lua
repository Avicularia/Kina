-- Kina







local _, C = ...






local function firstName(n) return ((n or ""):match("^%s*([^%s%-]+)") or ""):lower() end
C.FirstName = firstName

function C.GroupMemberName(name)
  if not name or not (IsInGroup and IsInGroup()) then return nil end
  local want = firstName(name)
  if want == "" then return nil end
  local raid = IsInRaid and IsInRaid()
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  for i = 1, raid and n or (n - 1) do
    local unit = raid and ("raid" .. i) or ("party" .. i)
    if UnitExists and UnitExists(unit) then
      local nm, realm = UnitName(unit)
      if nm and firstName(nm) == want then
        return nm .. "-" .. ((realm and realm ~= "" and realm or (C.Realm() or "")):gsub("%s", ""))
      end
    end
  end
  return nil
end
function C.InGroupName(name)
  return C.GroupMemberName(name) ~= nil
end






C.heardAt = {}
function C.Heard(name)
  if type(name) ~= "string" or name == "" then return end
  local t = GetTime and GetTime() or 0
  local was = C.heardAt[firstName(name)]
  C.heardAt[name] = t; C.heardAt[firstName(name)] = t


  if (not was or t - was > 60) and C.db and C.db.forgive and C.db.forgive.pending and #C.db.forgive.pending > 0 and C.ResendForgive then
    C.After(2, C.ResendForgive)
  end
end

function C.GuildOnline(name)
  local want = firstName(tostring(name or ""))
  if want == "" or not (IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then return false end
  for i = 1, math.min(GetNumGuildMembers() or 0, 1000) do
    local nm, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
    if nm and firstName(nm) == want then return online == true end
  end
  return false
end




C.gone = {}
C.kinaWhispered = {}
function C.IsGone(name)
  local k = firstName(name)
  local g = C.gone[k]
  if not g then return false end
  local h = C.heardAt[name] or C.heardAt[k]
  if h and h > g then C.gone[k] = nil; return false end
  return true
end
function C.MarkGone(name)
  local k = firstName(name)
  if k == "" then return end
  C.gone[k] = GetTime and GetTime() or 0
  if C.Net and C.Net.Gone then pcall(C.Net.Gone, name) end
end
if hooksecurefunc and C_ChatInfo and C_ChatInfo.SendAddonMessage then
  pcall(hooksecurefunc, C_ChatInfo, "SendAddonMessage", function(prefix, _, kind, target)
    if kind == "WHISPER" and type(prefix) == "string" and prefix:sub(1, 4) == "Kina" and type(target) == "string" then
      C.kinaWhispered[firstName(target)] = GetTime and GetTime() or 0
    end
  end)
end
do
  local fmt = ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing."
  local esc = fmt:gsub("[%(%)%.%-%+%*%?%[%]%^%$]", "%%%0")
  local pat = "^" .. esc:gsub("%%s", "(.+)") .. "$"
  local function filter(_, _, msg)
    local who = type(msg) == "string" and msg:match(pat)
    if not who then return false end
    local k = firstName(who)
    local t = C.kinaWhispered[k]
    if t and (GetTime and GetTime() or 0) - t < 20 then



      local mine = UnitName and firstName(UnitName("player") or "") or nil
      if k ~= mine and (C.gone[k] or 0) < t then C.MarkGone(who) end
      return true
    end
    return false
  end
  C.OfflineFilter = filter
  if ChatFrame_AddMessageEventFilter then ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", filter) end
end

function C.CanWhisper(name)
  if type(name) ~= "string" or name == "" then return false end
  local want = firstName(name)
  if want == "" then return false end
  if UnitName and want == firstName(UnitName("player") or "") then return true end
  if C.IsGone(name) then return false end
  if IsInGroup and IsInGroup() then
    local raid = IsInRaid and IsInRaid()
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    for i = 1, raid and n or (n - 1) do
      local unit = raid and ("raid" .. i) or ("party" .. i)
      if UnitExists and UnitExists(unit) then
        local nm = UnitName(unit)
        if nm and firstName(nm) == want then return not (UnitIsConnected and UnitIsConnected(unit) == false) end
      end
    end
  end

  if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
    local n = GetNumGuildMembers() or 0
    for i = 1, math.min(n, 1000) do
      local nm, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
      if nm and firstName(nm) == want then return online == true end
    end
  end

  if C_FriendList and C_FriendList.GetFriendInfo then
    local ok, fi = pcall(C_FriendList.GetFriendInfo, want)
    if ok and type(fi) == "table" and fi.connected ~= nil then return fi.connected == true end
  end



  local t = C.heardAt[name] or C.heardAt[want]
  return t ~= nil and ((GetTime and GetTime() or 0) - t) < 120
end





function C.TrackOnly() return C.settings and C.settings.trackOnly == true or false end
local function isTracker(a) return a and type(a.flags) == "string" and a.flags:find("t", 1, true) ~= nil end
C.IsTrackerAuthor = isTracker
function C.SetTrackOnly(v)
  v = v and true or false
  if v == C.TrackOnly() then return true end
  if v and C.session and C.session.sync then
    C.Print("|cffff8040stop your group farm first:|r tracker only can't change in the middle of a shared farm.")
    return false
  end
  C.settings.trackOnly = v or nil
  C.Log("track", v and "on" or "off")
  if v then
    C.Print("|cffffc54aTracker only:|r Kina tracks your farms, but you're not part of group farms and earn no Renown. Your group's Kinas have been told.")
  else
    C.Print("|cff33ff66Tracker only is off:|r you're back in group farms and earning Renown.")
  end
  if C.Share and C.Share.Announce then pcall(C.Share.Announce, true) end
  if C.Refresh then pcall(C.Refresh) end
  return true
end




function C.FarmMates()
  local set, n = {}, 1
  set[firstName(UnitName and UnitName("player") or "")] = true
  local S = C.Share
  if C.TrackOnly() then return set, n end
  for _, a in pairs(S and S.DB and S.DB().authors or {}) do
    if a.name and a.seen and C.Now() - a.seen < 1800 and C.InGroupName(a.name) and not isTracker(a) then
      local k = firstName(a.name)
      if k ~= "" and not set[k] then set[k] = true; n = n + 1 end
    end
  end
  return set, n
end
function C.IsFarmMate(name) return (C.FarmMates())[firstName(name)] == true end

function C.GroupSize()
  if IsInRaid and IsInRaid() then return math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1) end
  if IsInGroup and IsInGroup() then return math.max(1, GetNumGroupMembers and GetNumGroupMembers() or 1) end
  return 1
end

local function short(name) return name and (name:match("^([^%-]+)") or name) or "?" end


function C.GroupMates()
  local out = {}
  if not (IsInGroup and IsInGroup()) then return out end
  local raid = IsInRaid and IsInRaid()
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  for i = 1, raid and n or (n - 1) do
    local unit = raid and ("raid" .. i) or ("party" .. i)
    if UnitExists and UnitExists(unit) and not (UnitIsUnit and UnitIsUnit(unit, "player")) then
      local cls = UnitClass and select(2, UnitClass(unit))
      out[#out + 1] = { name = short(UnitName(unit)), class = cls or "?" }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

local function key(list, field)
  local t = {}
  for _, m in ipairs(list or {}) do t[#t + 1] = m[field] or "?" end
  table.sort(t)
  return table.concat(t, ",")
end
local function nice(cls) return cls and (cls:sub(1, 1) .. cls:sub(2):lower()) or "?" end
local function names(list)
  local t = {}
  for _, m in ipairs(list or {}) do t[#t + 1] = m.name end
  return table.concat(t, ", ")
end
local function classes(list)
  local t = {}
  for _, m in ipairs(list or {}) do t[#t + 1] = nice(m.class) end
  return table.concat(t, ", ")
end




function C.FarmLeader()
  if not (C.GroupSize and C.GroupSize() > 1) then return nil, true end
  local me = UnitName("player")
  local best = me
  local S = C.Share
  local now = C.Now()
  for _, a in pairs(S and S.DB and S.DB().authors or {}) do
    local nm = a.name and (a.name:match("^([^%-]+)") or a.name)
    if nm and a.seen and now - a.seen < 900 and C.InGroupName(a.name) and nm:lower() < best:lower() then best = nm end
  end
  return best, best == me
end





function C.MeasuredRate(npc)
  if not npc then return nil end
  local mates = C.GroupMates()
  local nowNames, nowClasses = key(mates, "name"), key(mates, "class")
  local tiers = {}
  for _, s in ipairs(C.db.sessions or {}) do
    local k = s.byNpc and s.byNpc[npc]
    if s.result and k and (s.kills or 0) > 0 and k / s.kills >= 0.5 and (s.result.secs or 0) >= 300 then
      local party = s.party or {}
      if #party == #mates then
        local tier
        if key(party, "name") == nowNames then tier = 1
        elseif key(party, "class") == nowClasses then tier = 2
        else tier = 3 end
        local t = tiers[tier]
        if not t then t = { income = 0, secs = 0, n = 0, party = party }; tiers[tier] = t end

        t.income = t.income + ((s.split and s.split.each) or s.result.total or 0)
        t.secs = t.secs + s.result.secs
        t.n = t.n + 1
      end
    end
  end
  for tier = 1, 3 do
    local t = tiers[tier]
    if t and t.secs > 0 then
      local label
      if #mates == 0 then label = "your solo farms"
      elseif tier == 1 then label = "with " .. names(t.party)
      elseif tier == 2 then label = "with another " .. classes(t.party) .. " (" .. names(t.party) .. ")"
      else label = "with other classes (" .. classes(t.party) .. ": " .. names(t.party) .. ")" end
      return { rate = t.income * 3600 / t.secs, n = t.n, label = label, tier = tier, hours = t.secs / 3600 }
    end
  end
end





function C.FarmIncome(s)
  local m = s.money or {}
  local cash = (m.coin or 0) + (m.pickpocket or 0) + (m.vendor or 0) + (m.other or 0)
  local items = 0
  for id, n in pairs(s.items or {}) do

    local v, route = C.FarmValue(id)
    local each = v or 0
    if route == "AUCTION" or route == "SELL" then each = each / (1 - (C.settings.ahCut or 0.05)) end
    items = items + each * n
  end
  return math.floor(cash + items + 0.5)
end


local function settle(incomes)
  local total, n = 0, 0
  for _, v in pairs(incomes) do total = total + v; n = n + 1 end
  local each = n > 0 and total / n or 0
  local pay, get = {}, {}
  for who, v in pairs(incomes) do
    local d = v - each
    if d > 0.5 then pay[#pay + 1] = { who = who, amt = d } elseif d < -0.5 then get[#get + 1] = { who = who, amt = -d } end
  end
  table.sort(pay, function(a, b) return a.amt > b.amt end)
  table.sort(get, function(a, b) return a.amt > b.amt end)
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

C.Settle = settle




function C.ShowGroupSplit(s)

end

function C.OnGroupSplit(by, from)

end


function C.TrySettle(s)

end


function C.FarmEnded(s)
  if not s or s.sync then return end
  local mates = C.GroupMates()

  local seen, party = {}, {}

  for _, m in ipairs(s.party or {}) do if not seen[m.name] and C.IsFarmMate(m.name) then seen[m.name] = true; party[#party + 1] = m end end
  for _, m in ipairs(mates) do if not seen[m.name] and C.IsFarmMate(m.name) then seen[m.name] = true; party[#party + 1] = m end end
  table.sort(party, function(a, b) return a.name < b.name end)
  s.party = party
  if #party == 0 then return end
  s.myIncome = C.FarmIncome(s)
  s.partners = s.partners or {}

  for _, m in ipairs(party) do
    local e = C.db.farmIn and C.db.farmIn[m.name]
    if e and math.abs((e.stop or 0) - (s.stop or 0)) < 3600 and (e.stop or 0) >= s.start then s.partners[m.name] = e.income end
  end
  if C.Share and C.Share.SendFarm then C.Share.SendFarm(s) end

end


function C.OnPartnerFarm(name, start, stop, income)
  name = short(name)
  C.db.farmIn = C.db.farmIn or {}
  C.db.farmIn[name] = { start = start, stop = stop, income = income, t = C.Now() }

  local cur = C.session
  if cur and cur.g and stop >= (cur.start or 0) and C.InGroupName and C.InGroupName(name) then
    C.StopSession(math.min(stop, C.Now()), "group stopped", false, true)
    return
  end
  for _, s in ipairs(C.db.sessions or {}) do
    if s.party and s.myIncome and not s.settled and math.abs((s.stop or 0) - stop) < 3600 then
      for _, m in ipairs(s.party) do
        if m.name == name then
          s.partners = s.partners or {}; s.partners[name] = income
          C.TrySettle(s)
          return
        end
      end
    end
  end
end



local asked, greeted = {}, {}
function C.ResetSyncAsks() wipe(asked) end
local function inGroup(name) return C.InGroupName(name) end
function C.OnKinaMate(name, char, tries)
  local full = name
  if C.ResendMailConfirms then pcall(C.ResendMailConfirms, name) end
  name = short(name)
  if asked[name] or not char or not char.class then return end
  if not inGroup(full) then

    if (tries or 0) < 3 and C.After then C.After(3, function() C.OnKinaMate(full, char, (tries or 0) + 1) end) end
    return
  end
  asked[name] = true
  if not greeted[name] then
    greeted[name] = true
    C.Print(string.format("%s runs Kina: syncing scans, loot and community drop data (progress on the scan bar).", name))
  end



  if C.Pair and C.Pair.OnKinaMate then pcall(C.Pair.OnKinaMate, name) end
end
C.On("GROUP_ROSTER_UPDATE", function()

  for name in pairs(asked) do
    if not C.InGroupName(name) then asked[name] = nil end
  end
  if C.Refresh then C.Refresh() end
end)







do
  local LOGO = "|TInterface\\AddOns\\Kina\\Media\\KinaLogo:0:0:0:0|t "
  local cache = {}
  local function hasKina(sender)
    if type(sender) ~= "string" or sender == "" then return false end
    local k = (sender:match("^[^%-]+") or sender):lower()
    local c = cache[k]
    local now = C.Now()
    if c and now - c.t < 120 then return c.v end
    local v = false
    if UnitName and k == (UnitName("player") or ""):lower() then v = true
    else
      local pr = C.Share and C.Share.ProfileOf and C.Share.ProfileOf(sender)
      v = (pr and type(pr.seen) == "number" and now - pr.seen < 30 * 86400) and true or false
    end
    cache[k] = { t = now, v = v }
    return v
  end
  C.HasKina = hasKina
  function C.ChatLogoOn() return not (C.settings and C.settings.chatLogo == false) end
  local function filter(_, _, msg, sender, ...)
    if not C.ChatLogoOn() or type(msg) ~= "string" then return false end




    local guid = select(10, ...)
    local mine = (type(guid) == "string" and UnitGUID and guid == UnitGUID("player"))
      or (C.IsMyChar and type(sender) == "string" and pcall(C.IsMyChar, sender) and C.IsMyChar(sender))
    if mine then return false, LOGO .. msg, sender, ... end
    local ok, yes = pcall(hasKina, sender)
    if ok and yes then return false, LOGO .. msg, sender, ... end
    return false
  end
  C._chatFilter = filter
  if ChatFrame_AddMessageEventFilter then
    for _, ev in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY",
      "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
      "CHAT_MSG_CHANNEL", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }) do
      ChatFrame_AddMessageEventFilter(ev, filter)
    end
  end
end
