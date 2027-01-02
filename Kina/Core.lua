-- Kina


local ADDON, C = ...
C.Dialogs = C.Dialogs or {}
C.name = "Kina"
C.version = "3.0.0"




function C.Reload()
  local f = (type(C_UI) == "table" and C_UI.Reload) or rawget(_G, "ReloadUI")
  if f then f(); return true end
  if rawget(_G, "ConsoleExec") then ConsoleExec("reloadui"); return true end
  if C.Print then C.Print("Type /reload to finish.") end
  return false
end



C.FARM_MIN_SECS = 600





C.PUBLIC_VERSION = "3.0.0"


C.BUILD = 2594
C.PUBLIC = true



local function moved(name, space, new)
  C[name] = function(...)
    local t = _G[space]
    local f = type(t) == "table" and t[new] or _G[name]
    if f then return f(...) end
  end
end
moved("GetItemInfo", "C_Item", "GetItemInfo"); moved("GetItemInfoInstant", "C_Item", "GetItemInfoInstant")
moved("GetItemCount", "C_Item", "GetItemCount"); moved("GetItemIcon", "C_Item", "GetItemIconByID")
moved("GetItemCooldown", "C_Container", "GetItemCooldown")
function C.GetNumSkillLines()
  if C_SkillInfo and C_SkillInfo.GetNumSkillLines then return C_SkillInfo.GetNumSkillLines() or 0 end
  return GetNumSkillLines and GetNumSkillLines() or 0
end

function C.GetSkillLineInfo(i)
  if C_SkillInfo and C_SkillInfo.GetSkillLineInfo then
    local s = C_SkillInfo.GetSkillLineInfo(i)
    if not s then return nil end
    return s.name, s.isHeader, not s.isCollapsed, s.rank, s.tempPoints, s.modifier, s.maxRank, s.skillID
  end
  if GetSkillLineInfo then return GetSkillLineInfo(i) end
end





local TRIP = 3
local guardSaid = false
local function tripped(name)
  if guardSaid then return end
  guardSaid = true
  if C.Print then pcall(C.Print, "|cffff8040one part of Kina hit an error and was switched off so your game keeps running smoothly (" .. tostring(name) .. ").|r /reload brings it back. Please report it with your Kina version.") end
end
local function note(name, err) if C.LogError then pcall(C.LogError, name, err) end end

function C.Safe(name, fn)
  if type(fn) ~= "function" then return fn end
  local errs, off = 0, false
  return function(...)
    if off then return end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    errs = errs + 1; note(name, a)
    if errs >= TRIP then off = true; tripped(name) end
  end
end




local pclock = debugprofilestop
C.SLOW_MS = 12
function C.Slow(name, ms)
  local d = C.db
  if not d or type(name) ~= "string" then return end
  local s = d.slow

  if type(s) ~= "table" or type(s.by) ~= "table" or s.v ~= C.version then s = { by = {}, since = time and time() or 0, v = C.version }; d.slow = s end
  local e = s.by[name]
  if not e then
    local n = 0
    for _ in pairs(s.by) do n = n + 1 end
    if n >= 80 then return end
    e = { n = 0, max = 0, sum = 0 }; s.by[name] = e
  end
  e.n = e.n + 1; e.sum = math.floor(e.sum + ms + 0.5); e.t = time and time() or 0
  if ms > e.max then e.max = math.floor(ms + 0.5) end
end

function C.Where(level)
  if not debugstack then return "?" end



  local ok, st = pcall(debugstack, (level or 2) + 1, 6, 0)
  if not ok or type(st) ~= "string" then return "?" end
  local first
  for line in st:gmatch("[^\n]+") do
    local f, n = line:match("([%w_]+%.lua)\"?%]?:(%d+)")
    if f then
      first = first or (f .. ":" .. n)
      if f ~= "Core.lua" then return f .. ":" .. n end
    end
  end
  return first or "?"
end

function C.Timed(name, fn, ...)
  local t0 = pclock and pclock()
  local a, b, c = fn(...)
  if t0 then local dt = pclock() - t0; if dt >= C.SLOW_MS then C.Slow(name, dt) end end
  return a, b, c
end
function C.GuardScript(frame, script, name, fn)
  if not frame then return end
  if type(fn) ~= "function" then return frame:SetScript(script, fn) end
  local errs = 0
  frame:SetScript(script, function(...)
    local t0 = pclock and pclock()
    local ok, err = pcall(fn, ...)
    if t0 then local dt = pclock() - t0; if dt >= C.SLOW_MS then C.Slow(script .. " " .. tostring(name), dt) end end
    if not ok then
      errs = errs + 1; note(name, err)
      if errs >= TRIP then pcall(frame.SetScript, frame, script, nil); tripped(name) end
    end
  end)
end


function C.PlayerBags()
  local t = { 0, 1, 2, 3, 4 }
  local B = Enum and Enum.BagIndex
  if B and B.ReagentBag then t[#t + 1] = B.ReagentBag end
  return t
end
function C.BankBags()
  local B = Enum and Enum.BagIndex
  if B and B.BankBag_1 then
    local t = { B.Bank or -1 }
    for i = 1, 7 do if B["BankBag_" .. i] then t[#t + 1] = B["BankBag_" .. i] end end
    if B.Reagentbank then t[#t + 1] = B.Reagentbank end
    return t
  end
  return { -1, 5, 6, 7, 8, 9, 10 }
end


function C.MailIsOpen() if MailFrame and MailFrame.IsShown then return MailFrame:IsShown() and true or false end end
function C.MerchantIsOpen() if MerchantFrame and MerchantFrame.IsShown then return MerchantFrame:IsShown() and true or false end end


function C.Admin() return not C.PUBLIC end



local ADMIN_KEY = 4138906054
local function keyOf(s)
  local x = 5381
  for i = 1, #s do x = (x * 33 + s:lower():byte(i)) % 4294967296 end
  return x
end
function C.Unlocked() return not C.PUBLIC or (C.settings and C.settings.adminUnlocked == true) or false end
function C.TryUnlock(text)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return nil end
  if keyOf(text) == ADMIN_KEY then
    C.settings.adminUnlocked = true
    C.Print("|cff33ff66team code accepted:|r the Try buttons are on (You tab), and this is a dev install: it never freezes other players' Kinas.")
    if C.Share and C.Share.Announce then pcall(C.Share.Announce, true) end
    return true
  end
  if C.settings.adminUnlocked then
    C.settings.adminUnlocked = nil
    if C.Cos and C.Cos.preview then for k in pairs(C.Cos.preview) do C.Cos.preview[k] = nil end end
    C.Print("the Try buttons are off.")
    if C.Share and C.Share.Announce then pcall(C.Share.Announce, true) end
  else C.Print("|cffff8040that code isn't right.|r") end
  return false
end




C.SCHEMA = 1

local floor = math.floor





C.fonts = {}
local texts = setmetatable({}, { __mode = "k" })
function C.TextScale()
  local s = C.settings and C.settings.textScale or 1
  return math.max(0.7, math.min(1.5, tonumber(s) or 1))
end




local DESIGN = { GameFontNormal = 12, GameFontNormalSmall = 10, GameFontNormalLarge = 16, GameFontHighlight = 12, GameFontHighlightSmall = 10,
  GameFontHighlightLarge = 16, GameFontDisable = 12, GameFontDisableSmall = 10, GameFontNormalHuge = 20 }
local SAMPLE = "Buy the materials, 1,234g 56s an hour (estimated)"
local fits, probe = {}, nil
function C.FontFit(file, flags)
  local key = tostring(file) .. "|" .. tostring(flags)
  if fits[key] then return fits[key] end
  if not probe then
    local h = CreateFrame("Frame"); h:Hide()
    probe = h:CreateFontString(nil, "BACKGROUND")
  end
  local function wide(path, fl)
    if not pcall(probe.SetFont, probe, path, 20, fl or "") then return 0 end
    probe:SetText(SAMPLE)
    return (probe.GetUnboundedStringWidth and probe:GetUnboundedStringWidth()) or probe:GetStringWidth() or 0
  end
  local own, theirs = wide("Fonts\\FRIZQT__.TTF", ""), wide(file, flags)
  if own <= 0 or theirs <= 0 then return 1 end
  fits[key] = math.max(0.78, math.min(1, own / theirs))
  return fits[key]
end
function C.Font(name)
  local k = C.fonts[name]
  if k then return k end
  local src = _G[name]
  if not (CreateFont and src and src.GetFont) then return name end
  local file, size, flags = src:GetFont()
  if not file then return name end
  k = CreateFont("Kina" .. name)
  k:CopyFontObject(src)
  size = math.min(size, DESIGN[name] or size) * C.FontFit(file, flags)
  k.kinaBase = { file, size, flags or "" }
  k:SetFont(file, size * C.TextScale(), flags or "")


  if name == "GameFontDisableSmall" or name == "GameFontDisable" then k:SetTextColor(0.80, 0.72, 0.60) end
  C.fonts[name] = k
  return k
end
function C.Text(parent, layer, name)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  local obj = C.Font(name or "GameFontHighlightSmall")
  if type(obj) == "string" then obj = _G[obj] end
  if obj and fs.SetFontObject then fs:SetFontObject(obj) end
  texts[fs] = obj
  return fs
end

function C.Shrink(fs, w, least)
  local file, size, flags = fs:GetFont()
  if not (file and size) then return end
  fs.kinaFull = fs.kinaFull or size
  fs:SetFont(file, fs.kinaFull, flags or "")
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  local have = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth() or 0
  if have > w and have > 0 then fs:SetFont(file, math.max(least or fs.kinaFull * 0.7, fs.kinaFull * w / have), flags or "") end
  fs:SetWidth(w)
end



local function textWindow(fs)
  local f, depth = fs:GetParent(), 0
  while f and depth < 25 do
    local p = f.GetParent and f:GetParent()
    if (f.GetObjectType and f:GetObjectType() == "ScrollFrame") or not p or p == UIParent then return f end
    f, depth = p, depth + 1
  end
end
local function noteText(kind, win, txt, px)
  if not (C.db and C.Net and C.Net.IAmDeveloper and C.Net.IAmDeveloper()) then return end
  C.db.textLog = type(C.db.textLog) == "table" and C.db.textLog or {}
  local log = C.db.textLog
  if #log >= 120 then return end
  local w = (win.GetName and win:GetName()) or "?"
  txt = tostring(txt):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):sub(1, 70)
  for _, x in ipairs(log) do if x.v == C.version and x.k == kind and x.w == w and x.s:gsub("%d+", "0") == txt:gsub("%d+", "0") then return end end
  log[#log + 1] = { v = C.version, k = kind, w = w, tab = C.UI and C.UI.tab, s = txt, px = math.floor(px + 0.5) }
end
function C.NoteText(kind, words) noteText(kind, UIParent, words, 0) end
function C.CheckText()
  if InCombatLockdown and InCombatLockdown() then return end
  local seen = {}
  for fs in pairs(texts) do
    local ok, vis = pcall(fs.IsVisible, fs)
    local txt = ok and vis and fs:GetText()
    if txt and txt ~= "" and fs.GetLeft then
      local l, r, t, b = fs:GetLeft(), fs:GetRight(), fs:GetTop(), fs:GetBottom()
      local win = l and textWindow(fs)
      local wl, wr = win and win:GetLeft(), win and win:GetRight()
      if l and r and t and b and wl and wr then

        local pr = fs:GetParent()
        local k = (win:GetEffectiveScale() or 1) / math.max(0.01, (pr and pr:GetEffectiveScale()) or 1)
        local over = r - wr * k
        if over > 1 and l < wr * k then
          noteText("past the edge", win, txt, over)
          if (fs:GetNumPoints() or 1) < 2 then
            if fs.SetWordWrap then fs:SetWordWrap(false) end
            fs:SetWidth(math.max(10, wr * k - l - 8))
          end
        end

        local w = math.min(r - l, fs:GetStringWidth() or 0)
        local j = fs.GetJustifyH and fs:GetJustifyH() or "LEFT"
        local x1 = j == "RIGHT" and r - w or j == "CENTER" and (l + r - w) / 2 or l
        local list = seen[pr] or {}; seen[pr] = list
        for _, o in ipairs(list) do
          local dx, dy = math.min(x1 + w, o[2]) - math.max(x1, o[1]), math.min(t, o[3]) - math.max(b, o[4])
          if dx > 3 and dy > 3 then noteText("on top of", win, txt .. " / " .. o[5], dx) end
        end
        list[#list + 1] = { x1, x1 + w, t, b, txt }
      end
    end
  end
end
local checkAt
function C.CheckTextSoon()
  if checkAt then return end
  checkAt = true
  if C.After then C.After(0.6, function() checkAt = nil; pcall(C.CheckText) end) else checkAt = nil end
end
function C.ApplyTextScale(s)
  if s then C.settings.textScale = math.floor(s * 20 + 0.5) / 20 end
  local scale = C.TextScale()
  for _, k in pairs(C.fonts) do
    local b = k.kinaBase
    if b then k:SetFont(b[1], b[2] * scale, b[3]) end
  end

  for fs, obj in pairs(texts) do if fs.SetFontObject and obj then fs:SetFontObject(obj) end end
  if C.OnTextScale then C.OnTextScale(scale) end
end


function C.Print(msg)
  local f = DEFAULT_CHAT_FRAME
  if f and f.AddMessage then f:AddMessage("|cff4fc3f7Kina|r: " .. tostring(msg)) end
end



function C.SafeChat(msg, chan, target)
  if not (SendChatMessage and msg) or C.chatBlocked then return false end
  if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
    local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
    if ok and locked then return false end
  end
  C.chatTry = GetTime and GetTime() or 0
  local ok
  if target ~= nil then ok = pcall(SendChatMessage, msg, chan, nil, target) else ok = pcall(SendChatMessage, msg, chan) end
  return ok and not C.chatBlocked
end


C.FOUNDER_REALM = "CAMWOW US2 Realm 5 PvE"
C.FOUNDER = { deputize = true, deputy = true, avic = true, kina = true, hybana = true }
function C.IsFounder(name, realm)
  if type(name) ~= "string" then return false end
  local n, r = name:match("^([^%-]+)%-(.+)$")
  n = (n or name):lower()
  r = r or realm or (C.Realm and C.Realm())
  return C.FOUNDER[n] == true and r == C.FOUNDER_REALM
end
function C.Now() return (GetServerTime and GetServerTime()) or time() end


function C.Money(cp)
  if type(cp) ~= "number" or cp ~= cp then return "?" end
  local neg = cp < 0; cp = floor(math.abs(cp) + 0.5)
  local g, s, c = floor(cp / 10000), floor(cp / 100) % 100, cp % 100
  local out
  if g > 0 then out = string.format("%dg %02ds", g, s)
  elseif s > 0 then out = string.format("%ds %02dc", s, c)
  else out = string.format("%dc", c) end
  return (neg and "-" or "") .. out
end


function C.MoneyFull(cp)
  if type(cp) ~= "number" or cp ~= cp then return "?" end
  local neg = cp < 0; cp = floor(math.abs(cp) + 0.5)
  local g, s, c = floor(cp / 10000), floor(cp / 100) % 100, cp % 100
  local out
  if g > 0 then out = string.format("%dg %02ds %02dc", g, s, c)
  elseif s > 0 then out = string.format("%ds %02dc", s, c)
  else out = string.format("%dc", c) end
  return (neg and "-" or "") .. out
end

function C.Pct(x) return string.format("%.0f%%", (x or 0) * 100) end

function C.ItemIDFromLink(link)
  if type(link) ~= "string" then return nil end
  return tonumber(link:match("item:(%d+)"))
end



function C.Plain(v)
  if v ~= nil and issecretvalue and issecretvalue(v) then return nil end
  return v
end
function C.NPCIDFromGUID(guid)
  if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id), "npc" end
  if kind == "GameObject" then return tonumber(id), "object" end
  return nil
end


function C.VersionFamily()
  local v = GetBuildInfo and select(1, GetBuildInfo()) or "0"
  local major, minor = tostring(v):match("^(%d+)%.(%d+)")
  return major and (major .. "." .. minor) or tostring(v)
end






local function goodRealm(r) return type(r) == "string" and r ~= "" and r ~= "?" end
C.GoodRealm = goodRealm
function C.Realm()
  local r = GetRealmName and GetRealmName()
  local db = KinaDB
  if goodRealm(r) then
    if type(db) == "table" then db.lastRealm = r end
    return r
  end
  if type(db) == "table" then
    if goodRealm(db.lastRealm) then return db.lastRealm end
    local only, n = nil, 0
    local seen = {}
    local function see(x) if goodRealm(x) and not seen[x] then seen[x] = true; only = x; n = n + 1 end end
    if type(db.realms) == "table" then for k in pairs(db.realms) do see(k) end end
    see(db.profileRealm)
    if type(db.markets) == "table" then for k in pairs(db.markets) do see((tostring(k):match("^(.-)|"))) end end
    if n == 1 then db.lastRealm = only; return only end
  end
  local nr = GetNormalizedRealmName and GetNormalizedRealmName()
  if goodRealm(nr) then return nr end
  if UnitFullName then local _, fr = UnitFullName("player"); if goodRealm(fr) then return fr end end
  return r or ""
end
function C.MarketKey()
  local realm = C.Realm()
  if not goodRealm(realm) then realm = "?" end
  local faction = (UnitFactionGroup and UnitFactionGroup("player")) or "?"
  return realm .. "|" .. faction
end



function C.FixMarketKey()
  local d = C.db
  if not (d and type(d.markets) == "table") then return end
  local key = C.MarketKey()
  local realm, faction = key:match("^(.-)|(.*)$")
  if not realm or realm == "" or realm == "?" or faction == "?" then return end
  local good = d.markets[key]
  if type(good) ~= "table" then good = { items = {}, history = {} }; d.markets[key] = good end
  good.items = good.items or {}; good.history = good.history or {}
  local function fold(m)
    if m == good or type(m) ~= "table" then return end
    if (m.scanTime or 0) > (good.scanTime or 0) then
      for k, v in pairs(m) do if k ~= "history" then good[k] = v end end
    end
    for id, days in pairs(m.history or {}) do
      if type(days) == "table" then
        good.history[id] = good.history[id] or {}
        for day, p in pairs(days) do if good.history[id][day] == nil then good.history[id][day] = p end end
      end
    end
  end
  for k, m in pairs(d.markets) do
    local r, f = tostring(k):match("^(.-)|(.*)$")
    if f == faction and (r == "" or r == "?") then fold(m); d.markets[k] = nil end
  end
  if C.market ~= good then fold(C.market); C.market = good end

  if type(d.chars) == "table" then
    for k, ch in pairs(d.chars) do
      local nm = tostring(k):match("^(.-)%-$")
      if nm and nm ~= "" and type(ch) == "table" then
        local gk = nm .. "-" .. realm
        local g = d.chars[gk]
        if type(g) ~= "table" then d.chars[gk] = ch
        else for kk, vv in pairs(ch) do g[kk] = vv end end
        d.chars[k] = nil
      end
    end
    local ck = ((UnitName and UnitName("player")) or "?") .. "-" .. realm
    if C.charKey ~= ck and d.chars[ck] then C.charKey = ck; C.char = d.chars[ck] end
  end
end
if CreateFrame then
  local mf = CreateFrame("Frame")
  mf:RegisterEvent("PLAYER_ENTERING_WORLD")
  mf:SetScript("OnEvent", function(self) if C.db then pcall(C.FixMarketKey); if C.market then self:UnregisterAllEvents() end end end)
end


local defaults = {
  schema = C.SCHEMA,
  settings = {
    ahCut = 0.05,
    depositFloor = 100,
    vendorMargin = 0.10,
    killsPerHour = 60,
    launchTime = 1793833200,
    minDealProfit = 100,
    hudShown = true,
    kinaScans = true,
    craftPrices = true,
    autoScan = true,
    farmSound = true,
    farmPreset = 0,


    pos = {},
    picksPerHour = 120,
    textScale = 1.15,
    tooltip = true,
    minROI = 0,
    worthOnly = false,
  },
  markets = {},
  items = {},
  vendor = {},
  noDE = {},
  noVend = {},
  loot = {},
  nodes = {},
  sessions = {},
  stock = {},
  chars = {},
}

local function fill(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then
      if type(v) == "table" then dst[k] = {}; fill(dst[k], v) else dst[k] = v end
    elseif type(v) == "table" and type(dst[k]) == "table" and k == "settings" then
      fill(dst[k], v)
    end
  end
end




local PROFILE_KEYS = { "log", "sessions", "activeSession", "settles", "forgive", "payout", "vouch",
  "mentor", "mark", "farmIn", "seenMail", "share", "pair", "parked" }
C.PROFILE_KEYS = PROFILE_KEYS





local function blank(r) return r == nil or r == "" or r == "?" end

local function foldBlank(back, now)
  for _, k in ipairs(PROFILE_KEYS) do
    local b, n = back[k], now[k]
    if k == "sessions" and type(b) == "table" and type(n) == "table" then
      local seen, all = {}, {}
      for _, x in ipairs(b) do if type(x) == "table" then seen[x.start or 0] = true; all[#all + 1] = x end end
      for _, x in ipairs(n) do if type(x) == "table" and not seen[x.start or 0] then seen[x.start or 0] = true; all[#all + 1] = x end end
      table.sort(all, function(x, y) return (x.start or 0) > (y.start or 0) end)


      back[k] = all
    elseif k == "log" then


      if type(b) ~= "table" or type(b.lines) ~= "table" or #b.lines == 0 then back[k] = n end
    elseif type(b) == "table" and type(n) == "table" then

      local function sig(x)
        if type(x) ~= "table" then return tostring(x) end
        return tostring(x.t) .. "|" .. tostring(x.who) .. "|" .. tostring(x.ref) .. "|" .. tostring(x.start) .. "|" .. tostring(x.kind)
      end
      local function mergeInto(dst, src)
        if dst[1] ~= nil or src[1] ~= nil then
          local have = {}
          for _, x in ipairs(dst) do have[sig(x)] = true end
          for _, x in ipairs(src) do if not have[sig(x)] then dst[#dst + 1] = x; have[sig(x)] = true end end
        else
          for k3, v3 in pairs(src) do if dst[k3] == nil then dst[k3] = v3 end end
        end
      end
      for kk, vv in pairs(n) do
        if b[kk] == nil then b[kk] = vv
        elseif type(b[kk]) == "table" and type(vv) == "table" then mergeInto(b[kk], vv) end
      end
    elseif b == nil then back[k] = n end
  end
end
function C.RealmProfile(db, cur)
  cur = cur or C.Realm() or ""
  if type(db.realms) ~= "table" then db.realms = {} end
  if blank(cur) then C.realmPending = true; return end
  C.realmPending = nil
  local was = db.profileRealm
  if type(was) == "string" and blank(was) then
    local back = db.realms[cur]
    if type(back) == "table" then
      local now = {}
      for _, k in ipairs(PROFILE_KEYS) do now[k] = db[k] end
      foldBlank(back, now)
      for _, k in ipairs(PROFILE_KEYS) do db[k] = back[k] end
      db.realms[cur] = nil
      C.realmRestored = true
    end
    db.realms[""] = nil; db.realms["?"] = nil
    db.profileRealm = cur
    return
  end
  if type(was) ~= "string" then


    local best, bn = nil, 0
    for k, m in pairs(type(db.markets) == "table" and db.markets or {}) do
      local r, n = tostring(k):match("^(.-)|"), 0
      if type(m) == "table" and type(m.items) == "table" then for _ in pairs(m.items) do n = n + 1 end end
      if r and n > bn then best, bn = r, n end
    end
    was = best or cur
  end
  if was ~= cur then
    local out = {}
    for _, k in ipairs(PROFILE_KEYS) do out[k] = db[k]; db[k] = nil end
    db.realms[was] = out
    local back = db.realms[cur]
    if type(back) == "table" then
      for _, k in ipairs(PROFILE_KEYS) do db[k] = back[k] end
      db.realms[cur] = nil
    elseif type(out.share) == "table" and type(out.share.opts) == "table" then

      local o = {}; for k, v in pairs(out.share.opts) do o[k] = v end
      db.share = { opts = o }
    end
    C.realmSwitched = { from = was, to = cur, fresh = type(back) ~= "table" }
  end
  db.profileRealm = cur
end

function C.InitDB()


  if type(KinaDB) ~= "table" or next(KinaDB) == nil then
    if type(KinaScoutCDB) == "table" and next(KinaScoutCDB) ~= nil then
      KinaDB = KinaScoutCDB
      C.migrated = true
    else
      KinaDB = KinaDB or {}
    end
  end
  C.RealmProfile(KinaDB)

  if C.realmPending and CreateFrame then
    local rf = CreateFrame("Frame")
    rf:RegisterEvent("PLAYER_LOGIN"); rf:RegisterEvent("PLAYER_ENTERING_WORLD")
    rf:SetScript("OnEvent", function(self)
      if not C.realmPending then self:UnregisterAllEvents(); return end
      C.RealmProfile(KinaDB)
      if C.realmPending then return end
      self:UnregisterAllEvents()
      fill(KinaDB, defaults)
      if C.realmRestored and C.Print then
        C.Print("|cff40ff40your farms and Kina level are back.|r A blank realm name on Nov 20 had hidden them; Kina has put them back with everything since.")
      end
    end)
  end

  if C.Sanitize then
    local n = C.Sanitize(KinaDB)
    if n and n > 0 then
      C.dataRepaired = n

      KinaDB.repairs = type(KinaDB.repairs) == "table" and KinaDB.repairs or {}
      table.insert(KinaDB.repairs, 1, { t = (GetServerTime and GetServerTime()) or 0, v = C.version, n = n, paths = C.repairPaths or {} })
      while #KinaDB.repairs > 10 do table.remove(KinaDB.repairs) end
    end
  end
  fill(KinaDB, defaults)

  if KinaDB.settings and not KinaDB.settings.text115 then
    if KinaDB.settings.textScale == 1 then KinaDB.settings.textScale = 1.15 end
    KinaDB.settings.text115 = true
  end
  C.db = KinaDB
  C.settings = C.db.settings
  local key = C.MarketKey()
  local m = C.db.markets[key]
  if not m then m = { items = {}, history = {} }; C.db.markets[key] = m end
  m.items = m.items or {}; m.history = m.history or {}
  C.market = m

  if C.RepairMisfiled then
    local ok, did = pcall(C.RepairMisfiled)
    if ok and did and C.After then
      C.After(8, function()
        local r = C.repairedScan
        if r and C.Print then C.Print(string.format("fixed your auction prices: the scan from %s had %d listings (your faction's house usually has about %d), so it was the neutral house's. It's now filed there, and your faction's prices come from the Kina network or your next scan at your own auction house.", date and date("%H:%M", r.t) or "earlier", r.rows or 0, r.usual or 0)) end
      end)
    end
  end


  if type(m.vel) == "table" then for id, v in pairs(m.vel) do if type(v) ~= "table" or not v.f then m.vel[id] = nil end end end
  C.charKey = ((UnitName and UnitName("player")) or "?") .. "-" .. (C.Realm() or "?")
  pcall(C.CarryRename, C.charKey)
  C.db.chars[C.charKey] = C.db.chars[C.charKey] or { prof = {} }
  C.char = C.db.chars[C.charKey]
  local g = UnitGUID and UnitGUID("player")
  if type(g) == "string" and not (issecretvalue and issecretvalue(g)) then C.char.guid = g end
end




C.RENAMED = { ["Deputy-CAMWOW US2 Realm 5 PvE"] = "Deputize-CAMWOW US2 Realm 5 PvE" }
function C.CarryRename(newKey)
  local chars = C.db and C.db.chars
  if not chars then return end
  local old
  local g = UnitGUID and UnitGUID("player")
  local me = ((UnitName and UnitName("player")) or "?") .. "-" .. (C.Realm and C.Realm() or "?")
  if me == newKey and type(g) == "string" and not (issecretvalue and issecretvalue(g)) then
    for k, ch in pairs(chars) do if k ~= newKey and type(ch) == "table" and ch.guid == g then old = k end end
  end
  old = old or (C.RENAMED[newKey] and chars[C.RENAMED[newKey]] and not (chars[newKey] and chars[newKey].renamedFrom) and C.RENAMED[newKey])
  if not old or not chars[old] then return end
  local cur = chars[newKey]
  local moved = chars[old]

  if type(cur) == "table" then for k, v in pairs(cur) do if moved[k] == nil or type(v) ~= "table" then moved[k] = v end end end
  moved.renamedFrom = old
  chars[newKey] = moved
  chars[old] = nil

  local led = C.db.ledger
  for _, e in ipairs(type(led) == "table" and led.trades or {}) do if e.char == old then e.char = newKey end end
  for _, f in ipairs(type(C.db.farms) == "table" and C.db.farms or {}) do if type(f) == "table" and f.char == old then f.char = newKey end end
  if type(C.db.ahHeld) == "table" and C.db.ahHeld[old] then C.db.ahHeld[newKey] = C.db.ahHeld[old]; C.db.ahHeld[old] = nil end
  C.renamedNow = { from = old, to = newKey }
end


local frame = CreateFrame("Frame", "KinaEventFrame")
C.frame = frame


local early = {}
local function blocked(event, addon, func)
  if addon ~= ADDON then return end


  if C.chatTry and GetTime and GetTime() - C.chatTry < 1 then C.chatBlocked = true end
  local rec = { event = event, func = tostring(func), t = C.Now(), stage = C.stage or "?", v = C.version }

  if InCombatLockdown then rec.combat = InCombatLockdown() and true or false end
  if C.lastSend then rec.lastSend = C.lastSend.k; rec.sendAgo = (GetTime and GetTime() or 0) - C.lastSend.t end
  if C.lastEvent then rec.lastEvent = C.lastEvent end
  if C.lastAction then rec.lastAction = C.lastAction.what; rec.actAgo = (GetTime and GetTime() or 0) - C.lastAction.t end
  if not C.db then table.insert(early, rec); return end
  C.db.blocked = C.db.blocked or {}
  table.insert(C.db.blocked, 1, rec)
  while #C.db.blocked > 20 do table.remove(C.db.blocked) end

  if not C.blockSaid then
    C.blockSaid = true
    C.Print("the game blocked one of Kina's actions (you won't see this again until /reload)")
  end
end
C.FlushBlocked = function() for _, r in ipairs(early) do C.db.blocked = C.db.blocked or {}; table.insert(C.db.blocked, 1, r) end; early = {} end
frame:RegisterEvent("ADDON_ACTION_BLOCKED")
frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
local handlers = {}

function C.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}

    if event ~= "ADDON_LOADED" and event ~= "INIT" then
      C.stage = "registering " .. event
      pcall(frame.RegisterEvent, frame, event)
      C.stage = "loading"
    end
  end
  table.insert(handlers[event], fn)
  C.handlerAt = C.handlerAt or setmetatable({}, { __mode = "k" })
  C.handlerAt[fn] = C.Where(2)
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "ADDON_LOADED" then
    local name = ...
    if name == ADDON then
      C.InitDB()
      C.FlushBlocked()
      C.ready = true
      C.stage = "running"

      C.After(3, function()
        C.Print("version " .. C.version .. " loaded. /kina opens the window.")

        if C.PUBLIC and not C.settings.welcomed then
          C.settings.welcomed = C.Now()
          C.Print("|cffffc54aWelcome!|r Press Start on the Kina widget when you farm. Group with other Kina users: everyone's widget shows the same totals, and farming together earns Renown.")
        end
        if C.dataRepaired then C.Print("|cffff8040some of Kina's saved data was damaged and has been cleaned up (" .. C.dataRepaired .. " entries).|r") end
        if C.migrated then C.Print("your Kina Scout C data was moved over. You can delete the old KinaScoutC folder after this session.") end
      end)
      for _, fn in ipairs(handlers.INIT or {}) do
        local ok, err = pcall(fn)
        if not ok then C.Print("init error: " .. tostring(err)) end
      end
    end
    return
  end
  if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then blocked(event, ...); return end
  if not C.ready then return end
  local list = handlers[event]
  if not list then return end
  C.lastEvent = event


  if issecretvalue and (event:find("^CHAT_MSG") or event == "UI_ERROR_MESSAGE" or event == "UI_INFO_MESSAGE") then
    local a, b = ...
    if issecretvalue(a) or (issecretvalue(b) and (event == "CHAT_MSG_ADDON" or not event:find("^CHAT_MSG"))) then return end
    if issecretvalue(b) then
      for _, fn in ipairs(list) do
        local ok, err = pcall(fn, event, a, nil, select(3, ...))
        if not ok then C.LogError(event, err) end
      end
      return
    end
  end
  for _, fn in ipairs(list) do
    local t0 = pclock and pclock()
    local ok, err = pcall(fn, event, ...)
    if t0 then local dt = pclock() - t0; if dt >= C.SLOW_MS then C.Slow(event .. " " .. tostring(C.handlerAt and C.handlerAt[fn] or "?"), dt) end end
    if not ok then C.LogError(event, err) end
  end
end)


local errSaid = false
function C.LogError(where, err)
  if not C.db then return end
  C.db.errlog = C.db.errlog or {}
  local key = tostring(where) .. ": " .. tostring(err)
  for _, e in ipairs(C.db.errlog) do
    if e.msg == key then e.n = (e.n or 1) + 1; e.last = C.Now(); return end
  end
  table.insert(C.db.errlog, 1, { msg = key, n = 1, first = C.Now(), last = C.Now(), v = C.version })
  while #C.db.errlog > 40 do table.remove(C.db.errlog) end
  if C.debug or not errSaid then
    errSaid = true
    C.Print("|cffff8040an error was logged|r (" .. tostring(where) .. "). Play on; if something looks wrong, please report it on the Feedback page (Kina > Help > Feedback).")
  end
end




function C.SavePos(f, key)
  local point, _, rel, x, y = f:GetPoint(1)
  if point then C.settings.pos[key] = { point, rel, math.floor(x + 0.5), math.floor(y + 0.5) } end
end

function C.RestorePos(f, key, ...)
  local p = C.settings.pos[key]
  f:ClearAllPoints()
  if type(p) == "table" and p[1] then f:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else f:SetPoint(...) end
end



function C.IsMyChar(name)
  local want = tostring(name or ""):match("^([^%-]+)")
  if not want or want == "" then return false end
  want = want:lower()
  if UnitName and tostring(UnitName("player") or ""):lower() == want then return true end
  for k in pairs(C.db and C.db.chars or {}) do
    if tostring(k):match("^([^%-]+)"):lower() == want then return true end
  end
  return false
end
local dragFns = setmetatable({}, { __mode = "k" })

function C.DragBy(f, piece)
  local fn = dragFns[f]
  if not (fn and piece) then return end
  piece:EnableMouse(true)
  piece:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then fn[1]() end end)
  piece:SetScript("OnMouseUp", function(_, btn) if btn == "LeftButton" and C.dragging == f then fn[2]() end end)
end
function C.MakeDraggable(f, key, handle, onMoved)
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")


  if f.SetDontSavePosition then pcall(f.SetDontSavePosition, f, true) end
  local function start()
    if InCombatLockdown and InCombatLockdown() and f:IsProtected() then return end
    C.dragging = f
    f:StartMoving()
  end
  local function stop()
    f:StopMovingOrSizing()
    C.dragging = nil
    if C.refreshAfterDrag and C.Refresh then C.refreshAfterDrag = nil; C.Refresh() end
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end

    local l, b = f:GetLeft(), f:GetBottom()
    if l and b then f:ClearAllPoints(); f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b) end
    C.SavePos(f, key)
    if onMoved then onMoved(f) end
  end


  if handle and C.Skin and C.Skin.On() then
    f:RegisterForDrag(); f:SetScript("OnDragStart", nil); f:SetScript("OnDragStop", nil)
  else
    f:SetScript("OnDragStart", start); f:SetScript("OnDragStop", stop)
  end
  dragFns[f] = { start, stop }
  if C.Window then C.Window(f) end



  if handle and C.Skin and C.Skin.On() and CreateFrame and not f.kinaGrips then
    f.kinaGrips = {}
    local T, IN = 14, 28
    local function grip(side)
      local g = CreateFrame("Frame", nil, f)
      if side == "LEFT" then g:SetPoint("TOPLEFT", -6, -IN); g:SetPoint("BOTTOMLEFT", -6, IN); g:SetWidth(T)
      elseif side == "RIGHT" then g:SetPoint("TOPRIGHT", 6, -IN); g:SetPoint("BOTTOMRIGHT", 6, IN); g:SetWidth(T)
      else g:SetPoint("BOTTOMLEFT", IN, -6); g:SetPoint("BOTTOMRIGHT", -IN, -6); g:SetHeight(T) end
      g:SetFrameLevel((f:GetFrameLevel() or 1) + 19)
      g:EnableMouse(true)
      g:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then start() end end)
      g:SetScript("OnMouseUp", function(_, btn) if btn == "LeftButton" and C.dragging == f then stop() end end)
      f.kinaGrips[side] = g
    end
    grip("LEFT")
    if not f.kinaResizes then grip("RIGHT"); grip("BOTTOM") end
  end
  if handle then

    handle:EnableMouse(true)
    handle:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then start() end end)
    handle:SetScript("OnMouseUp", function(_, btn) if btn == "LeftButton" and C.dragging == f then stop() end end)
    handle:SetScript("OnHide", function() if C.dragging == f then stop() end end)
  end



  local name = f.GetName and f:GetName()
  if handle and C.Skin and C.Skin.On() and (name == "KinaFrame" or name == "KinaDetail") then
    C.IronGrab(f, start, stop, { outset = name == "KinaFrame" and 16 or 14 })
  end
end






function C.IronGrab(f, start, stop, o)
  o = o or {}
  local T, O, GRIP, XGAP = 8, o.outset or 14, o.grip or 26, o.xgap or 36
  local function strip(p1, p2, x1, y1, x2, y2, w, h)
    local e = CreateFrame("Frame", nil, f)
    e:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    e:SetPoint(p1, f, p1, x1, y1); e:SetPoint(p2, f, p2, x2, y2)
    if w then e:SetWidth(w) end; if h then e:SetHeight(h) end
    e:EnableMouse(true)
    e:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then start() end end)
    e:SetScript("OnMouseUp", function(_, btn) if btn == "LeftButton" and C.dragging == f then stop() end end)
    e:SetScript("OnHide", function() if C.dragging == f then stop() end end)
    return e
  end
  f.ironGrab = {
    strip("TOPLEFT", "TOPRIGHT", -O, O, -XGAP, O, nil, T + O),
    strip("TOPLEFT", "BOTTOMLEFT", -O, -T, -O, 0, T + O, nil),
    strip("TOPRIGHT", "BOTTOMRIGHT", O, -XGAP, O, GRIP, T + O, nil),
    strip("BOTTOMLEFT", "BOTTOMRIGHT", T, -O, -GRIP, -O, nil, T + O),
  }
  return f.ironGrab
end




function C.StyleGrip(grip, tip)
  if C.Skin and C.Skin.Grip(grip) then
    grip:HookScript("OnEnter", function(self) if GameTooltip then C.TipOwner(self); GameTooltip:AddLine(tip or "Drag to resize", 1, 1, 1, true); GameTooltip:Show() end end)
    grip:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return
  end
  grip:SetSize(26, 26)
  local bg = grip:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(1, 0.62, 0, 0.18)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  local n = grip.GetNormalTexture and grip:GetNormalTexture()
  if n and n.SetVertexColor then n:SetVertexColor(1, 0.62, 0) end
  grip:SetScript("OnEnter", function(self)
    bg:SetColorTexture(1, 0.62, 0, 0.4)
    if GameTooltip then C.TipOwner(self); GameTooltip:AddLine(tip or "Drag to resize", 1, 1, 1, true); GameTooltip:Show() end
  end)
  grip:SetScript("OnLeave", function() bg:SetColorTexture(1, 0.62, 0, 0.18); if GameTooltip then GameTooltip:Hide() end end)
end





local SCALE_MIN, SCALE_MAX = 0.6, 1.5
function C.ScaleGrip(f, key, minScale, maxScale)
  local SCALE_MIN = minScale or SCALE_MIN
  local SCALE_MAX = maxScale or SCALE_MAX
  local saved = C.settings.pos[key]
  if type(saved) == "number" then f:SetScale(math.max(SCALE_MIN, math.min(SCALE_MAX, saved))) end
  local grip = CreateFrame("Button", nil, f)
  grip:SetPoint("BOTTOMRIGHT", -2, 2); grip:SetFrameLevel(f:GetFrameLevel() + 20)
  C.StyleGrip(grip, "Drag to make this window bigger or smaller.")
  grip:SetScript("OnMouseDown", function(self)
    local l, t = f:GetLeft(), f:GetTop()
    if not (l and t) then return end
    local eff = f:GetEffectiveScale()

    self.pinX, self.pinY = l * eff, t * eff
    self.startX = GetCursorPosition()
    self.startScale = f:GetScale()
    self.width = math.max(100, f:GetWidth()) * eff
    C.GuardScript(self, "OnUpdate", "Core:582", function(g)
      local cx = GetCursorPosition()
      local scale = g.startScale * (1 + (cx - g.startX) / g.width)
      scale = math.max(SCALE_MIN, math.min(SCALE_MAX, scale))




      local step = math.min(0.005, 0.75 * g.startScale / math.max(1, g.width))
      if math.abs(scale - f:GetScale()) < step then return end
      f:SetScale(scale)
      local parentEff = (f:GetParent() or UIParent):GetEffectiveScale()
      local unit = parentEff * scale
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", g.pinX / unit, g.pinY / unit)
    end)
  end)
  grip:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    C.settings.pos[key] = math.floor(f:GetScale() * 100 + 0.5) / 100
  end)
  grip:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
  return grip
end



function C.TipOwner(owner)
  local tip = GameTooltip
  if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(tip, owner or UIParent)
  else tip:SetOwner(owner or UIParent, "ANCHOR_NONE"); tip:ClearAllPoints(); tip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -95, 110) end
  return tip
end


local jobs = {}
local urgentSet
local runner = CreateFrame("Frame")
runner:Hide()


local clock = debugprofilestop


function C.FrameBudget()
  local fps = GetFramerate and GetFramerate()
  if type(fps) ~= "number" or fps ~= fps or fps <= 0 or fps == math.huge then return 4 end
  return math.max(2, math.min(6, 250 / fps))
end
C.GuardScript(runner, "OnUpdate", "Core:615", function(self)
  local t0 = clock and clock() or 0
  local steps = 0
  repeat
    steps = steps + 1
    local job = jobs[1]
    if not job then self:Hide(); return end
    local ok, done = pcall(job)
    if not ok then
      if C.debug then C.Print("job error: " .. tostring(done)) end
      done = true
    end
    if done then table.remove(jobs, 1) end
  until not clock or (clock() - t0) > C.FrameBudget() or steps >= 40
end)
function C.Job(fn, urgent)
  if urgent then

    local pos = 1
    while jobs[pos] and urgentSet and urgentSet[jobs[pos]] do pos = pos + 1 end
    table.insert(jobs, pos, fn)
    urgentSet = urgentSet or setmetatable({}, { __mode = "k" }); urgentSet[fn] = true
  else table.insert(jobs, fn) end
  runner:Show()
end

function C.After(sec, fn)

  local at = C.Where(2)
  local safe = function()
    local t0 = pclock and pclock()
    local ok, err = pcall(fn)
    if t0 then local dt = pclock() - t0; if dt >= C.SLOW_MS then C.Slow("timer " .. at, dt) end end
    if not ok and C.LogError then pcall(C.LogError, "timer", err) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(sec, safe) else safe() end
end


C.On("PLAYER_LOGIN", function()
  local s = C.realmSwitched
  if not (s and C.After) then return end
  C.After(6, function()
    if s.fresh then
      C.Print(string.format("|cffffc54anew realm, new Kina profile:|r Kina level, standing and record start fresh on %s. Your %s profile is kept for when you play there.", s.to, s.from))
    else
      C.Print(string.format("|cffffc54awelcome back to %s:|r your Kina profile here is back (your %s one is kept).", s.to, s.from))
    end
  end)
end)





do
  local seen = {}
  local function note(ev, addon, fn)
    if addon ~= "Kina" then return end
    fn = tostring(fn or "?")
    C.db.blocked = C.db.blocked or {}
    local stack = debugstack and debugstack(3, 6, 0) or ""
    table.insert(C.db.blocked, 1, { t = C.Now and C.Now() or 0, ev = ev, fn = fn, v = C.version, stack = stack:sub(1, 600) })
    while #C.db.blocked > 8 do table.remove(C.db.blocked) end
    if not seen[fn] then
      seen[fn] = true
      if C.Print then C.Print("|cffff8040the game blocked an action:|r " .. fn .. " (" .. ev .. "). Kina saved the details; please report it on the Feedback page (Kina > Help > Feedback).") end
    end
  end
  local f = CreateFrame("Frame")
  f:RegisterEvent("ADDON_ACTION_FORBIDDEN"); f:RegisterEvent("ADDON_ACTION_BLOCKED")
  f:SetScript("OnEvent", function(_, ev, addon, fn) pcall(note, ev, addon, fn) end)
end
