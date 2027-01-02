local _, C = ...

















local P = {}
C.Pair = P
local GOLD, GREEN, GREY = "|cffffc54a", "|cff33ff66", "|cff9d9d9d"
local SNOOZE = 7 * 86400

local function first(n)
  if type(n) ~= "string" or (issecretvalue and issecretvalue(n)) then return nil end
  local f = n:match("^%s*([^%s%-]+)")
  if not f then return nil end
  return f:sub(1, 1):upper() .. f:sub(2):lower()
end
local function db()
  C.db.pair = C.db.pair or {}
  local d = C.db.pair
  d.snooze = d.snooze or {}
  d.offered = d.offered or {}
  return d
end
local function S() return C.Share end
local function myID() return S() and S().UID and S().UID() end
local function uidOf(name) return S() and S().UIDOf and S().UIDOf(name) end
local function nameOf(uid) return first(S() and S().NameOf and S().NameOf(uid)) end


local function mine() return C.Rep and C.Rep.Mine and C.Rep.Mine() end
function P.Partner() local m = mine(); return m and m.partner or nil end
function P.PartnerName()
  local m = mine()
  if not (m and m.partner) then return nil end
  return nameOf(m.partner) or m.partnerName
end
function P.IsPartner(name) local p = P.Partner(); return p ~= nil and uidOf(name) == p end
function P.Bonus(name)
  local m = mine()
  if not m or not m.partner then return 0, 0 end
  if name and uidOf(name) ~= m.partner then return 0, 0 end
  return m.pairBonus or 0, m.bondFarms or 0
end

local function send(op, uid)
  local Sh = S()
  if not (Sh and Sh.Send and myID()) or not uid then return false end
  local msg = table.concat({ "D", myID(), op, uid }, "|")
  local who = Sh.NameOf(uid)

  if not (who and C.InGroupName and C.InGroupName(who)) and Sh.CharsOf then
    for _, n in ipairs(Sh.CharsOf(uid)) do if C.InGroupName and C.InGroupName(n) then who = n; break end end
  end
  local ch = Sh.GroupChannel and Sh.GroupChannel()
  if ch and who and C.InGroupName and C.InGroupName(who) then return Sh.Send(msg, ch) end
  if not who then return false end
  local full = C.GroupMemberName and C.GroupMemberName(who)
  return Sh.Send(msg, "WHISPER", full or who)
end

local function pct(b) return math.floor((b or 0) * 100 + 0.5) end


local function notice(head, sub)
  if C.Toast and C.Toast.Notice then pcall(C.Toast.Notice, head, sub) end
end

local function begin(uid)
  local cur = P.Partner()
  if cur == uid then return end
  if cur then
    C.Log("partner", "off", cur)


    send("end", cur)
  end
  C.Log("partner", "on", uid, nameOf(uid) or "?")
  local b = P.Bonus()
  C.Print(string.format("%s%s is your Kina Partner|r (every character on their account). Farms together earn +%d%% Renown; the bond grows the longer you stay partners (up to +%d%%).",
    GREEN, P.PartnerName() or "?", pct(b), pct(C.Rep.PAIR_MAX)))
  notice("Kina Partners", string.format("You and %s are now Kina Partners.", P.PartnerName() or "?"))
  if C.Refresh then pcall(C.Refresh) end
end
local function finish(uid)
  if P.Partner() ~= uid then return false end
  C.Log("partner", "off", uid)
  if C.Refresh then pcall(C.Refresh) end
  return true
end


local pending = {}




local confirmF
function P.ConfirmEnd(newName, onYes)
  local curName = P.PartnerName() or "your partner"
  if not confirmF then
    local f = CreateFrame("Frame", "KinaPartnerEndConfirm", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(460, 210); f:SetPoint("CENTER", 0, 120); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
    f:EnableMouse(true)
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
    end
    if C.Skin and C.Skin.Panel then pcall(C.Skin.Panel, f) end
    f.warn = f:CreateFontString(nil, "OVERLAY"); f.warn:SetFont(STANDARD_TEXT_FONT, 22, "THICKOUTLINE")
    f.warn:SetPoint("TOP", 0, -30); f.warn:SetWidth(420); f.warn:SetJustifyH("CENTER"); f.warn:SetTextColor(1, 0.15, 0.1)
    f.sub = C.Text(f, "OVERLAY", "GameFontHighlight"); f.sub:SetPoint("TOP", f.warn, "BOTTOM", 0, -14); f.sub:SetWidth(400)
    f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.yes:SetSize(190, 26); f.yes:SetPoint("BOTTOMLEFT", 26, 20)
    f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.no:SetSize(190, 26); f.no:SetPoint("BOTTOMRIGHT", -26, 20)
    if C.Skin and C.Skin.Button then pcall(C.Skin.Button, f.yes); pcall(C.Skin.Button, f.no) end
    f.no:SetScript("OnClick", function() f:Hide() end)
    local t = 0
    C.GuardScript(f, "OnUpdate", "Pair:130", function(_, dt)
      t = t + dt
      f.warn:SetAlpha(0.35 + 0.65 * math.abs(math.sin(t * math.pi * 1.4)))
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "KinaPartnerEndConfirm") end
    confirmF = f
  end
  local f = confirmF
  f.warn:SetText(string.format("This will end your partnership with %s", curName))
  f.sub:SetText(string.format("%s becomes your Kina Partner instead. Your bond with %s is kept if you partner up again.", tostring(newName or "They"), curName))
  f.yes:SetText("End it, partner " .. tostring(newName or "up")); f.no:SetText("Keep " .. curName)
  f.yes:SetScript("OnClick", function() f:Hide(); onYes() end)
  f:Show()
  if C.Sound then pcall(C.Sound, "warn") end
end
local function replacing(uid)
  local cur = P.Partner()
  return cur and cur ~= uid
end

function P.Ask(name, confirmed)
  local uid = uidOf(name)
  if uid and not confirmed and replacing(uid) and not (C.IsMyChar and C.IsMyChar(name)) and P.Partner() ~= uid then
    P.ConfirmEnd(first(name) or name, function() P.Ask(name, true) end)
    return false
  end
  if not uid or uid == myID() or (C.IsMyChar and C.IsMyChar(name)) then
    if uid ~= myID() and not (C.IsMyChar and C.IsMyChar(name)) then C.Print("no Kina heard from " .. tostring(first(name) or name) .. " yet.") end
    return false
  end
  if P.Partner() == uid then C.Print(tostring(first(name)) .. " is already your partner."); return false end
  if not (C.InGroupName and C.InGroupName(name)) then C.Print("partner up with someone in your party."); return false end
  local t0 = GetTime and GetTime() or 0
  pending[uid] = t0
  send("ask", uid)
  C.Print(string.format("asked %s to be your Kina Partner.", first(name)))
  notice("Partner request sent", string.format("Waiting for %s to answer.", first(name) or "them"))

  if C.After then C.After(150, function()
    if pending[uid] == t0 then
      pending[uid] = nil
      C.Print(string.format("%s didn't answer your partner request. Ask again from their profile.", first(name) or "They"))
      notice("No answer", string.format("%s didn't answer your partner request.", first(name) or "They"))
    end
  end) end
  return true
end
function P.End()
  local cur = P.Partner()
  if not cur then C.Print("you don't have a partner."); return false end
  local nm = P.PartnerName() or "your partner"
  send("end", cur)
  finish(cur)
  C.Print(string.format("you and %s are no longer partners. Your bond is kept if you partner up again.", nm))
  return true
end

local function extraText(uid)
  local t = ""
  local chars = S() and S().CharsOf and S().CharsOf(uid) or {}
  if #chars > 1 then t = t .. "\n\nTheir characters: " .. table.concat(chars, ", ") .. "." end
  local bonds = C.Rep and C.Rep.BondOf and C.Rep.BondOf(uid) or 0
  if bonds > 0 then t = t .. string.format("\n\nYou already have a %s bond (+%d%%%%) together: it picks up where you left off.", C.Rep.BondText(bonds), math.floor(C.Rep.PairBonus(bonds) * 100 + 0.5)) end
  return t
end
local function popups()
  if not C.Dialogs or C.Dialogs.KINA_PAIR then return end
  local why = "Partners share a |cff33ff66bond crest|r on every character of their accounts. It grows with the gold you farm together."
  C.Dialogs.KINA_PAIR = {
    text = "%s runs Kina.\n\nMake them your Kina Partner?\n\n" .. why .. "%s",
    button1 = "Partner up", button2 = "Not now",
    timeout = 90, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnAccept = function(_, d) if d then P.Ask(d.name) end end,
    OnCancel = function(_, d, reason) if d and reason == "clicked" then db().snooze[d.uid] = C.Now()
      C.Print("no problem. To partner up later, click their portrait and use Partner up on their profile.") end end,
  }
  C.Dialogs.KINA_PAIR_ASK = {
    text = "%s wants you as their Kina Partner.\n\n" .. why .. "%s",
    button1 = "Accept", button2 = "No thanks",
    timeout = 120, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnAccept = function(_, d)
      if not d then return end
      local function yes() send("yes", d.uid); begin(d.uid) end
      if replacing(d.uid) then P.ConfirmEnd(d.name, yes) else yes() end
    end,
    OnCancel = function(_, d) if d then send("no", d.uid); C.Print(string.format("you said no thanks to %s. They've been told.", d.name or "them")) end end,
  }
end

local function onPair(from, rest)
  local uid, op, target = rest:match("^(%x+)|(%a+)|(%x+)$")
  if not uid or uid == myID() or target ~= myID() then return end

  if uidOf(from) ~= uid then return end
  local who = first(from) or "?"
  local now = GetTime and GetTime() or 0
  if op == "ask" then
    if P.Partner() == uid then send("yes", uid); return end
    if pending[uid] and now - pending[uid] < 300 then pending[uid] = nil; send("yes", uid); begin(uid); return end
    popups()
    local cur = P.Partner()
    local extra = extraText(uid) .. (cur and ("\n\n|cffff9933This ends your partnership with " .. (P.PartnerName() or "your partner") .. ".|r") or "")
    C.ShowPopup("KINA_PAIR_ASK", who, extra, { uid = uid, name = who })
  elseif op == "yes" then
    if pending[uid] and now - pending[uid] < 300 then pending[uid] = nil; begin(uid) end
  elseif op == "no" then
    if pending[uid] then
      pending[uid] = nil
      C.Print(who .. " said no thanks to partnering up.")
      notice("Partner request declined", who .. " said no thanks.")
    end
  elseif op == "end" then
    if finish(uid) then
      C.Print(string.format("%s ended your Kina partnership. Your bond is kept if you partner up again.", who))
      notice("Partnership ended", who .. " ended your Kina partnership. Your bond is kept.")
    end
  end
end


local offered = {}
function P.OnKinaMate(name)
  local uid = uidOf(name)
  if not uid or uid == myID() or offered[uid] then return end
  offered[uid] = true
  local cur = P.Partner()
  if cur == uid then
    local b, n = P.Bonus()
    C.Print(string.format("%syour partner %s is here:|r +%d%% Renown on what you farm together (%s bond).", GREEN, first(name) or "?", pct(b), C.Rep.BondText(n)))
    return
  end
  if cur then return end



  if db().offered[uid] then return end
  db().offered[uid] = C.Now()
  if C.TrackOnly and C.TrackOnly() then return end
  if C.settings and C.settings.noPairAsk then return end
  local sn = db().snooze[uid]
  if sn and C.Now() - sn < SNOOZE then return end
  popups()
  C.ShowPopup("KINA_PAIR", first(name) or "?", extraText(uid), { uid = uid, name = name })
end


local function onHello(from, uid, a)
  local cur = P.Partner()
  if not cur or uid ~= cur then return end
  local m = mine()
  local nm = first(a and a.char and a.char.from or from)
  if nm and C.Rep and C.Rep.HasChar and not C.Rep.HasChar(m and m.pchars, uid, nm) then C.Log("pairchar", uid, nm) end
end

C.On("INIT", function()
  local Sh = S()
  if Sh and Sh.kinds then
    Sh.kinds.D = onPair
    local prev = Sh.onHello
    Sh.onHello = function(from, uid, a, channel)
      if prev then prev(from, uid, a, channel) end
      pcall(onHello, from, uid, a)
    end
  end
end)
C.On("GROUP_ROSTER_UPDATE", function()
  for u in pairs(offered) do
    local n = S() and S().NameOf and S().NameOf(u)
    if not (n and C.InGroupName and C.InGroupName(n)) then offered[u] = nil end
  end
end)



function P.Short()
  local cur = P.Partner()
  if not cur then return GREY .. "none yet|r" end
  local b, n = P.Bonus()
  return string.format("%s%s|r  %s+%d%%|r", GOLD, P.PartnerName() or "?", GREEN, pct(b))
end
function P.Line()
  local cur = P.Partner()
  if not cur then return GREY .. "No partner yet: partner up with a Kina user in your party for +10%.|r" end
  local b, n = P.Bonus()
  local frac = C.Rep.BondFrac(n)
  return string.format("%sYour partner %s|r  %s+%d%%|r%s", GOLD, P.PartnerName() or "?", GREEN, pct(b),
    GREY .. "  ·  |r" .. C.Rep.BondText(n) .. GREY .. string.format(" bond, %d%% full", math.floor(frac * 100)) .. "|r")
end
