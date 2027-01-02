-- Kina

local _, C = ...
local Core = C.SyncCore
local F = {}
C.FarmSync = F

local node
local function first(n) return type(n) == "string" and not (issecretvalue and issecretvalue(n)) and n:match("^%s*([^%s%-]+)") or nil end
F.First = first
local function me() return first(UnitName and UnitName("player")) or "?" end


local function unitOf(name)
  if not (IsInGroup and IsInGroup()) then return nil end
  local raid = IsInRaid and IsInRaid()
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  for i = 1, raid and n or (n - 1) do
    local u = raid and ("raid" .. i) or ("party" .. i)
    if UnitExists and UnitExists(u) and first(UnitName(u)) == name then return u end
  end
end

local function leaderGone(name)
  if name == me() then return false end


  if not (IsInGroup and IsInGroup()) then return false end
  local u = unitOf(name)
  if not u then return true end
  if UnitIsConnected and UnitIsConnected(u) == false then return true end
  return false
end


function F.InGroup(name) return unitOf(name) ~= nil end

local declined = {}





local known
function F.Running()
  local k = known
  if not k or C.Now() - k.t > 150 then return nil end
  if not unitOf(k.leader) then return nil end
  if C.TrackOnly and C.TrackOnly() then return nil end
  local s = C.session
  if s and s.sync and s.sync.sid == k.sid then return nil end
  return k
end


function F.JoinRunning()
  local k = F.Running()
  if not k then return false end
  if declined[k.sid] then
    if C.Dialogs and StaticPopup_Show then
      C.Dialogs["KINA_FARM_DECLINED"] = C.Dialogs["KINA_FARM_DECLINED"] or {
        text = "%s's group farm is still running, and you said no to it.\n\nYou can't start your own farm until it ends. Join it now?",
        button1 = "Join", button2 = "Not now", timeout = 60, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        OnAccept = function(_, d) if d then declined[d.sid] = nil; F.Accept(d.sid, d.leader, d.label or "", d.camp or "") end end,
      }
      C.ShowPopup("KINA_FARM_DECLINED", k.leader, nil, k)
    end
    return true
  end
  F.Accept(k.sid, k.leader, k.label or "", k.camp or "")
  return true
end


local soloAsked = {}
function F.AskSolo(from, label, camp)
  local who = first(from) or from
  if soloAsked[who] and C.Now() - soloAsked[who] < 600 then return end
  soloAsked[who] = C.Now()
  if not (C.Dialogs and StaticPopup_Show) then return end
  C.Dialogs["KINA_FARM_SOLO"] = C.Dialogs["KINA_FARM_SOLO"] or {
    text = "%s started a farm: %s\n\nJoin it? If you say no, Kina tracks nothing for you until it ends.",
    button1 = "Join", button2 = "No thanks", timeout = 120, whileDead = true, hideOnEscape = false, preferredIndex = 3,
    OnAccept = function(_, d) if d and not C.session then C.StartSession(d.label ~= "" and d.label or nil, true, d.camp ~= "" and d.camp or nil) end end,
  }
  C.ShowPopup("KINA_FARM_SOLO", who, (label and label ~= "") and label or "farm", { label = label or "", camp = camp or "" })
end

F.answers = {}
function F.OnDecline(from, sid)
  local who = first(from)
  if not (who and sid and sid ~= "") then return end
  F.answers[sid] = F.answers[sid] or {}
  F.answers[sid][who] = "no"
  if F.RefreshRoster then pcall(F.RefreshRoster) end
end
F.declined = declined
local function onInvite(sid, leader, label, camp)
  if C.TrackOnly and C.TrackOnly() then return end
  if C.session and C.session.sync and C.session.sync.sid == sid then return end
  if not unitOf(leader) then return end
  known = { sid = sid, leader = leader, label = label, camp = camp, t = C.Now() }
  if C.RefreshWidget and not C.session then pcall(C.RefreshWidget) end
  if declined[sid] then return end





  local s = C.session
  if s and s.byParty and not s.sync and C.Now() - (s.start or 0) < 180 then
    C.Print(leader .. "'s farm is now a shared farm: joined it.")
    F.Accept(sid, leader, label, camp)
    return
  end
  if not (C.Dialogs and StaticPopup_Show) then return end
  C.Dialogs["KINA_FARM_INVITE"] = C.Dialogs["KINA_FARM_INVITE"] or {
    text = "%s's group farm is running: %s\n\nJoin it? Your widget shows what you make, and the farm counts for everyone in it.\nIf you say no, Kina tracks nothing for you until it ends.",
    button1 = "Join", button2 = "No thanks",
    timeout = 120, whileDead = true, hideOnEscape = false, preferredIndex = 3,
    OnAccept = function(_, d) F.Accept(d.sid, d.leader, d.label, d.camp) end,
    OnCancel = function(_, d, why)
      if not d or why == "timeout" then return end
      declined[d.sid] = true
      if C.Share and C.Share.SendFarmCmd then pcall(C.Share.SendFarmCmd, "decline", d.sid) end


      local cs = C.session
      if cs and cs.byParty and not cs.sync and C.Now() - (cs.start or 0) < 600 then
        C.session = nil; C.db.activeSession = nil
        C.Print("you're not in " .. tostring(d.leader) .. "'s farm.")
        if C.OnSessionChange then C.OnSessionChange() end
      end
    end,
  }
  C.ShowPopup("KINA_FARM_INVITE", leader, (label and label ~= "") and label or "farm",
    { sid = sid, leader = leader, label = label, camp = camp })
end

local function finish()

  local s = C.session
  if s and s.sync and s.sync.closed and not s.syncEnded then
    s.syncEnded = true

    local st = s.sync
    local last = st.chain and st.head and st.chain[st.head]
    if last and last.kind == "S" and last.data == "left" and not s.leftDungeon then
      C.Print("someone in the farm left the dungeon, so the farm is over.")
    end
    C.StopSession(nil, "group stopped", false, true)
  end
end

local function onChange()

  local s = C.session
  if s and s.sync and node and node.s == s.sync then
    local p = Core.Totals(s.sync).paused and true or false
    if p ~= (s.paused and true or false) then
      if p then s.paused, s.pauseAt = true, C.Now()
      else s.pausedSecs = (s.pausedSecs or 0) + (C.Now() - (s.pauseAt or C.Now())); s.paused, s.pauseAt = nil, nil end
      C.Print(p and "group farm paused: nothing counts until someone resumes." or "group farm resumed.")
    end
  end
  if C.RefreshWidget then C.RefreshWidget() end
  finish()
end







function F.Detach(sync)
  if node and sync and node.s == sync and not sync.closed then node.s = nil end
end

function F.Node()
  if not node then
    node = Core.new({
      me = me(),
      now = function() return C.Now() end,
      send = function(msg, to) if C.Share and C.Share.SendSync then C.Share.SendSync(msg, to) end end,

      sendBulk = function(msg) if C.Share and C.Share.SendSyncBulk then C.Share.SendSyncBulk(msg) end end,
      grouped = function() return IsInGroup and IsInGroup() and true or false end,
      price = function(id, suffix) return C.SplitValue and (C.SplitValue(id, suffix)) or 0 end,
      leaderGone = leaderGone,
      inGroup = function(name) return unitOf(name) ~= nil end,
      present = function(name)
        local u = unitOf(name)
        return u ~= nil and not (UnitIsConnected and UnitIsConnected(u) == false)
      end,
      onForged = function()
        local s = C.session
        if s and not s.forgedSaid then
          s.forgedSaid = true
          C.Print("|cffff4030Kina found loot in this farm's log under your name that you never looted.|r Kina doesn't count it for you.")
          if C.Share and C.Share.SendTamper then pcall(C.Share.SendTamper, s.label) end
        end
      end,
      onInvite = onInvite,
      onChange = onChange,
    })
  end
  node.env.me = me()
  return node
end


function F.Mates()
  if not C.FarmMates then return 1 end
  local _, n = C.FarmMates()
  return n or 1
end


function F.Begin(s, label, camp)
  if not (IsInGroup and IsInGroup()) or F.Mates() < 2 then return false end
  local n = F.Node()
  n:Start(label or s.label, camp)
  s.sync = n.s
  s.g = nil

  n:Observe("N", "1")
  C.Print("group farm started: Kina users in your group get an invite to join.")
  if F.ShowRoster then pcall(F.ShowRoster) end
  return true
end



function F.Upgrade()
  local s = C.session
  if not s or s.sync or s.byParty or s.paused then return end
  if C.Now() - (s.start or 0) > 120 then return end
  if F.Begin(s, s.label, s.camp) and C.OnSessionChange then C.OnSessionChange() end
end


function F.Accept(sid, leader, label, camp)
  local s = C.session


  if s and s.sync and s.sync.sid == sid then return end
  if s and not (s.sync and s.sync.sid == sid) then

    if s.byParty and not s.sync and C.Now() - (s.start or 0) < 180 then
      C.session = nil; C.db.activeSession = nil
    elseif s.sync then


      C.StopSession(nil, "joined another farm", nil, true)
    else C.StopSession() end
    if C.session then C.session = nil; C.db.activeSession = nil end
  end
  C.StartSession(label ~= "" and label or nil, true, camp ~= "" and camp or nil)
  local n = F.Node()
  n:Join(sid, leader)





  for _, old in ipairs(C.db.sessions or {}) do
    local os = old.sync
    if type(os) == "table" and os.sid == sid and os ~= n.s then
      local function copyT(t) local o = {}; for k, v in pairs(type(t) == "table" and t or {}) do o[k] = v end; return o end
      n.s.oseq = math.max(n.s.oseq or 0, tonumber(os.oseq) or 0)
      n.s.mine, n.s.mineAt = copyT(os.mine), copyT(os.mineAt)
      for k, v in pairs(type(os.outbox) == "table" and os.outbox or {}) do if type(v) == "table" then local c = copyT(v); c.t = 0; n.s.outbox[k] = c end end
      n:recoverOwn(os)
      break
    end
  end
  C.session.sync = n.s
  C.session.g = nil
  C.Print("joined " .. leader .. "'s group farm.")
end


function F.Observe(kind, data)
  local s = C.session
  if not (s and s.sync and node and node.s == s.sync) then return end
  node:Observe(kind, data)
end
function F.Active() local s = C.session; return s and s.sync and node and node.s == s.sync and true or false end





function F.CanReachLeader()
  if not F.Active() then return false end
  local s = node.s
  if s.leader == node:name() then return true end
  if node.env.grouped and not node.env.grouped() then return false end
  if node.env.leaderGone and node.env.leaderGone(s.leader) then return false end
  if node:now() - (s.lastHB or 0) > 30 then return false end
  return true
end

function F.Receive(from, payload)

  if type(payload) == "string" and payload:sub(1, 2) == "T|" and C.FlushUse then pcall(C.FlushUse, true) end
  F.Node():Receive(first(from) or from, payload)
end


function F.ToggleEntry(seq)
  local s = C.session and C.session.sync
  if not s then return end
  local ex = false
  for _, ev in ipairs(s.chain) do
    if ev.kind == "E" then
      local q, on = ev.data:match("^(%d+):(%d)$")
      if tonumber(q) == seq then ex = (on == "1") end
    end
  end
  F.Observe("E", seq .. ":" .. (ex and "0" or "1"))
end
function F.Excluded(s) return Core.Excluded(s) end


function F.View()
  local s = C.session and C.session.sync
  if not (s and node and node.s == s) then return nil end
  local t = Core.Totals(s)

  local tv = C.LootWorth and Core.Totals(s, C.LootWorth) or t
  return { secs = node:Elapsed(), net = tv.net, coin = tv.coin, items = tv.items, used = tv.used, kills = t.kills,
    paused = t.paused, byLooter = t.byLooter, heldBy = t.heldBy, members = t.members, noSplit = t.noSplit,
    behind = F.Behind(s) }, s.leader
end




function F.Behind(s)
  local now = C.Now()
  if (s.leaderHead or 0) > s.head then s.lagSince = s.lagSince or now else s.lagSince = nil end
  if s.lagSince and now - s.lagSince >= 4 then return true end
  for _, o in pairs(s.outbox or {}) do
    if now - (o.q or o.at or o.t or now) >= 10 then return true end
  end
  return false
end
function F.Totals(s, reprice) return Core.Totals(s, reprice) end
function F.Split(by) return Core.Split(by) end


local ticker = CreateFrame("Frame")
local acc = 0
C.GuardScript(ticker, "OnUpdate", "FarmSync:223", function(_, dt)
  acc = acc + dt
  if acc < 1 then return end
  acc = 0

  if node and node.s and ((C.session and C.session.sync == node.s) or (node.s.closed and C.Now() - (node.s.closedAt or C.Now()) < 190)) then
    local ok, err = pcall(node.Tick, node)
    if not ok and C.debug then C.Print("farm sync: " .. tostring(err)) end
  end
end)


C.On("INIT", function()
  C.After(3, function()
    local s = C.session
    if s and s.sync and not s.sync.closed then
      local n = F.Node()
      n:Resume(s.sync)
      C.Print("group farm resumed: catching up with " .. tostring(s.sync.leader) .. ".")
    end
  end)
end)






local roster
local READY, NOTREADY, WAITING = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-NotReady", "Interface\\RaidFrame\\ReadyCheck-Waiting"



local function vnum(v)
  local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)")
  return a and (tonumber(a) * 1e6 + tonumber(b) * 1e3 + tonumber(c)) or 0
end
function F.KinaVersionOf(name)
  local want = (tostring(name or ""):match("^([^%s%-]+)") or ""):lower()
  local sh = C.db and C.db.share
  if want == "" or not (sh and sh.authors) then return nil end
  local best, bestT
  for _, a in pairs(sh.authors) do
    local hit = a.name and (a.name:match("^([^%s%-]+)") or a.name):lower() == want
    if not hit and a.chars then for n in pairs(a.chars) do if (n:match("^([^%s%-]+)") or n):lower() == want then hit = true end end end
    if hit and a.ver and (not bestT or (a.seen or a.t or 0) > bestT) then best, bestT = a.ver, a.seen or a.t or 0 end
  end
  return best
end


local function publicV() return (C.Update and C.Update.Announced and C.Update.Announced()) or C.version end
function F.TooOld(name)
  local v = F.KinaVersionOf(name)
  return v and vnum(v) < vnum(publicV()) and v or nil
end
function F.RosterList()
  local s = C.session and C.session.sync
  local sid = s and s.sid
  local inFarm, said = {}, {}
  for n in pairs((node and s and node.s == s) and node:members() or {}) do inFarm[n:lower()] = true end
  for n, v in pairs(sid and F.answers[sid] or {}) do said[n:lower()] = v end

  local proper = {}
  local mine = me()
  proper[mine:lower()] = mine
  if IsInGroup and IsInGroup() then
    local raid = IsInRaid and IsInRaid()
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    for i = 1, raid and n or (n - 1) do
      local u = raid and ("raid" .. i) or ("party" .. i)
      local nm = UnitExists and UnitExists(u) and first(UnitName(u))
      if nm then proper[nm:lower()] = nm end
    end
  end
  local out, seen = {}, {}
  local function add(k)
    k = k:lower()
    if seen[k] or k == "" then return end
    seen[k] = true
    local st = (k == mine:lower() or inFarm[k]) and "yes" or (said[k] == "no" and "no" or "wait")
    local old = st == "wait" and F.TooOld(k) or nil
    if old then st = "old" end
    out[#out + 1] = { name = proper[k] or (k:sub(1, 1):upper() .. k:sub(2)), state = st, ver = old }
  end
  add(mine)
  local names = {}
  for n in pairs(C.FarmMates and C.FarmMates() or {}) do names[#names + 1] = n:lower() end
  for n in pairs(inFarm) do names[#names + 1] = n end
  table.sort(names)
  for _, n in ipairs(names) do add(n) end
  return out
end
local function buildRoster()
  local f = CreateFrame("Frame", "KinaFarmRoster", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(300, 140); f:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
  f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetFrameLevel(120); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true)
  f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.05, 0.04, 0.03, 0.95); f:SetBackdropBorderColor(0.94, 0.58, 0.03, 1)
  end
  f.title = C.Text(f, "OVERLAY", "GameFontNormalLarge"); f.title:SetPoint("TOP", 0, -12)
  if C.Cos and C.Cos.Font then C.Cos.Font(f.title, 18, "OUTLINE") end
  f.title:SetText("Group farm"); f.title:SetTextColor(1, 0.79, 0.36)
  f.sub = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -3)
  f.rows = {}
  f.close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(f.close) end
  f.close:SetSize(100, 22); f.close:SetPoint("BOTTOMRIGHT", -14, 12); f.close:SetText("Close")
  f.close:SetScript("OnClick", function() f:Hide() end)
  f.stop = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); if C.Skin then C.Skin.Button(f.stop) end
  f.stop:SetSize(120, 22); f.stop:SetPoint("BOTTOMLEFT", 14, 12); f.stop:SetText("End farm for all")
  f.stop:SetScript("OnClick", function() if C.session then C.StopSession() end; f:Hide() end)
  f.key = C.Text(f, "OVERLAY", "GameFontDisableSmall"); f.key:SetPoint("BOTTOM", 0, 40)
  f.key:SetText("|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t in   |TInterface\\RaidFrame\\ReadyCheck-NotReady:12|t said no   |TInterface\\RaidFrame\\ReadyCheck-Waiting:12|t no answer yet")
  f:Hide()
  return f
end
function F.RefreshRoster()
  if not (roster and roster:IsShown()) then return end
  if not (C.session and C.session.sync) then roster:Hide(); return end
  local list = F.RosterList()
  roster.sub:SetText(C.session.label or "")
  for i, e in ipairs(list) do
    local r = roster.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, roster); r:SetSize(260, 22)
      r.icon = r:CreateTexture(nil, "OVERLAY"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 4, 0)
      r.name = C.Text(r, "OVERLAY", "GameFontHighlight"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
      r.state = C.Text(r, "OVERLAY", "GameFontDisableSmall"); r.state:SetPoint("RIGHT", -4, 0)
      roster.rows[i] = r
    end
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 20, -54 - (i - 1) * 24)
    r.icon:SetTexture(e.state == "yes" and READY or ((e.state == "no" or e.state == "old") and NOTREADY or WAITING))
    r.name:SetText(e.name .. (e.name == me() and " |cff9d9d9d(you)|r" or ""))
    r.state:SetText(e.state == "yes" and "|cff3fd03fin the farm|r" or (e.state == "no" and "|cffff5050said no|r")
      or (e.state == "old" and ("|cffff8040old Kina (v" .. e.ver .. "): needs an update|r")) or "|cffffd040no answer yet|r")

    if e.state == "old" then
      roster.warned = roster.warned or {}
      local key = (C.session.sync.sid or "") .. e.name
      if not roster.warned[key] then
        roster.warned[key] = true
        C.Print(e.name .. "'s Kina is too old (v" .. e.ver .. ") to join your farm. They need to update Kina to v" .. tostring(publicV()) .. ".")
      end
    end
    r.entry = e
    r:Show()
  end
  for i = #list + 1, #roster.rows do roster.rows[i]:Hide() end
  roster:SetHeight(54 + #list * 24 + 64)


  local others = 0
  for _, e in ipairs(list) do if e.state == "yes" and e.name ~= me() then others = others + 1 end end
  if roster.stop then roster.stop:SetText(others > 0 and "End farm for all" or "Cancel farm") end
end
function F.ShowRoster()
  roster = roster or buildRoster()
  roster:Show(); roster:Raise()
  F.RefreshRoster()
end
F.RosterShown = function() return roster ~= nil and roster:IsShown() end
local rt = CreateFrame("Frame")
local racc = 0
C.GuardScript(rt, "OnUpdate", "FarmSync:520", function(_, dt)
  racc = racc + dt
  if racc < 1 then return end
  racc = 0
  if roster and roster:IsShown() then pcall(F.RefreshRoster) end
end)
