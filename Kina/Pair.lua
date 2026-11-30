local _, C = ...
-- Kina: Partners. 0.9.18 (Taylor: "Add an exp and rep bonus of 10% when selecting someone
-- as a Partner, bring back the old dialogue but revamp it so that if someone wants to
-- partner up with someone for a long time, there's incentive to do so.")
-- 0.9.19 (Taylor): partners are ACCOUNTS, never characters. Every Kina has its own Kina ID
-- (Share.lua's uid, one per account per realm); partners, bonds and these messages all
-- use it, and Kina remembers which characters belong to each Kina ID.
-- How it works:
--   - One partner at a time, and it takes both of you: one asks, the other accepts (or
--     you both ask). Each Kina writes "partner|on|<their Kina ID>|<name>" in its own log.
--   - Partners earn +10% Kina XP and standing on farms together (any character of your
--     partner's in the farm when it ends) and on payments with any of their characters.
--   - The bond grows with gold farmed together, level-scaled, up to +20% (~20 hours). 1.0.2b
--     The bond is kept per account: going back to an old partner picks up where you left.
--   - When a Kina user joins your party and you have no partner, Kina asks once (the old
--     partner popup, revamped). "Not now" leaves that account alone for 7 days.
--   - Either of you can end it (their profile page, or /kina partner end).
-- Messages (Share.lua kind "D"): D|myKinaID|op|theirKinaID, op = ask / yes / no / end.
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
  d.offered = d.offered or {} -- 2.0.9: [Kina ID] = when Kina offered to pair you (once, ever)
  return d
end
local function S() return C.Share end
local function myID() return S() and S().UID and S().UID() end
local function uidOf(name) return S() and S().UIDOf and S().UIDOf(name) end
local function nameOf(uid) return first(S() and S().NameOf and S().NameOf(uid)) end

-- the partner (a Kina ID), from the log (the log is the record; this only reads it)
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
  -- whichever of their characters is in my group right now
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
-- 2.0.9 (Taylor: "I don't know what happens when I say no, or when they say no"): every
-- outcome of a partner request shows on screen, not just in chat
local function notice(head, sub)
  if C.Toast and C.Toast.Notice then pcall(C.Toast.Notice, head, sub) end
end

local function begin(uid)
  local cur = P.Partner()
  if cur == uid then return end
  if cur then
    C.Log("partner", "off", cur)
    -- 2.1.10: your old partner's Kina is told, so it stops counting you as its partner
    -- (it used to keep thinking you were); both bonds are kept for going back
    send("end", cur)
  end
  C.Log("partner", "on", uid, nameOf(uid) or "?")
  local b = P.Bonus()
  C.Print(string.format("%s%s is your Kina Partner|r (every character on their account). Farms and payments together earn +%d%% XP and standing; the bond grows the longer you stay partners (up to +%d%%).",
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

------------------------------------------------------------------ asking
local pending = {} -- [Kina ID] = GetTime() I asked them

-- 2.1.10 (Taylor: "when selecting a new partner that ends a partnership, pop up one more
-- dialogue box with flashing large red text that says 'this will end your partnership
-- with z'"): one last check before a new partner replaces the one you have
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
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); f.sub:SetPoint("TOP", f.warn, "BOTTOM", 0, -14); f.sub:SetWidth(400)
    f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.yes:SetSize(190, 26); f.yes:SetPoint("BOTTOMLEFT", 26, 20)
    f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.no:SetSize(190, 26); f.no:SetPoint("BOTTOMRIGHT", -26, 20)
    if C.Skin and C.Skin.Button then pcall(C.Skin.Button, f.yes); pcall(C.Skin.Button, f.no) end
    f.no:SetScript("OnClick", function() f:Hide() end)
    local t = 0
    f:SetScript("OnUpdate", function(_, dt)
      t = t + dt
      f.warn:SetAlpha(0.35 + 0.65 * math.abs(math.sin(t * math.pi * 1.4))) -- flashing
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
-- 2.1.12 (Taylor: "please set my scarlet bond back up to 14%"): one repair, once, on the
-- developer's account: the bond with Scàrlet that a partner mix-up filed under another
-- account comes back at +14% (Rare, 3 gems). Never lowers a bond; never runs twice.
local SCARLET = "0f38a2b4796e"
C.On("INIT", function()
  if not C.After then return end
  C.After(10, function()
    if C.db.bondFix2112 then return end
    if not (C.Net and C.Net.IAmDeveloper and C.Net.IAmDeveloper()) then return end
    if P.Partner() ~= SCARLET or not (C.Rep and C.Rep.BondForBonus) then return end
    local want = C.Rep.BondForBonus(14)
    C.db.bondFix2112 = true
    if (C.Rep.BondOf(SCARLET) or 0) >= want then return end
    C.Log("bondset", SCARLET, want)
    if C.Rep.Invalidate then pcall(C.Rep.Invalidate) end
    C.Print(string.format("|cff6ee678Your bond with Scàrlet is restored:|r %s, +%d%%.", C.Rep.BondText(C.Rep.BondOf(SCARLET)),
      math.floor(C.Rep.PairBonus(C.Rep.BondOf(SCARLET)) * 100 + 0.5)))
    if C.Refresh then pcall(C.Refresh) end
  end)
end)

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
  -- no answer within 2.5 minutes: say so (their popup closes itself after 2)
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
      if replacing(d.uid) then P.ConfirmEnd(d.name, yes) else yes() end -- 2.1.10
    end,
    OnCancel = function(_, d) if d then send("no", d.uid); C.Print(string.format("you said no thanks to %s. They've been told.", d.name or "them")) end end,
  }
end

local function onPair(from, rest)
  local uid, op, target = rest:match("^(%x+)|(%a+)|(%x+)$")
  if not uid or uid == myID() or target ~= myID() then return end
  -- the sender must be a character that Kina ID has said hello from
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

------------------------------------------------------------------ the revamped dialog
local offered = {} -- [Kina ID] = true this session
function P.OnKinaMate(name)
  local uid = uidOf(name)
  if not uid or uid == myID() or offered[uid] then return end
  offered[uid] = true
  local cur = P.Partner()
  if cur == uid then
    local b, n = P.Bonus()
    C.Print(string.format("%syour partner %s is here:|r +%d%% XP and standing on what you do together (%s bond).", GREEN, first(name) or "?", pct(b), C.Rep.BondText(n)))
    return
  end
  if cur then return end -- one partner at a time: no nagging
  -- 2.0.9 (Taylor: "The partner question keeps popping up in a party with no changes"):
  -- Kina offers to pair you with someone once, ever. After that, and to change partners,
  -- it's the Partner up button on their profile.
  if db().offered[uid] then return end
  db().offered[uid] = C.Now()
  if C.TrackOnly and C.TrackOnly() then return end -- 0.9.20: no XP to share while tracker only
  if C.settings and C.settings.noPairAsk then return end
  local sn = db().snooze[uid]
  if sn and C.Now() - sn < SNOOZE then return end
  popups()
  C.ShowPopup("KINA_PAIR", first(name) or "?", extraText(uid), { uid = uid, name = name })
end

-- a character of my partner's account Kina hasn't logged yet: log it (payments with it count)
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

-- the line under the record heading on the You page
-- 1.0.0: the short form for the record row ("Kina Partner")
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
