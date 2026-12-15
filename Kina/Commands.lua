-- Kina: slash commands and profession capture.
local _, C = ...

-- "1g20s5c", "35s", "250" (copper) -> copper
function C.ParseMoney(s)
  if not s then return nil end
  s = s:lower()
  if s:match("^%d+$") then return tonumber(s) end
  local g = tonumber(s:match("(%d+)g")) or 0
  local sv = tonumber(s:match("(%d+)s")) or 0
  local c = tonumber(s:match("(%d+)c")) or 0
  local total = g * 10000 + sv * 100 + c
  return total > 0 and total or nil
end

local function readProfessions()
  local prof = {}
  if GetProfessions and GetProfessionInfo then
    for _, idx in ipairs({ GetProfessions() }) do
      if idx then
        local name, _, rank = GetProfessionInfo(idx)
        if name then prof[name] = rank end
      end
    end
  end
  if next(prof) == nil and GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, header, _, rank = GetSkillLineInfo(i)
      if name and not header and rank then prof[name] = rank end
    end
  end
  if next(prof) then C.char.prof = prof end
  -- Lockpicking is a skill line, not a profession
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, header, _, rank, _, _, maxRank = GetSkillLineInfo(i)
      if name and not header and name:lower():find("lockpick", 1, true) then
        C.char.lockpicking = rank; C.char.lockpickingMax = maxRank
      end
    end
  end
  C.char.level = UnitLevel and UnitLevel("player")
  C.char.class = UnitClass and select(2, UnitClass("player"))
end
C.On("PLAYER_LOGIN", readProfessions)
C.On("SKILL_LINES_CHANGED", readProfessions)
C.On("PLAYER_LEVEL_UP", readProfessions)

local help = {
  "/kina - open or close the window",
  "/kina bags | farms | deals | vendor | crafts | favor | track | ledger | session - open a tab",
  "/kina track [item link or id] - track or untrack an item",
  "/kina auto - open or don't open with the auction house",
  "/kina scan - full AH scan (shares the 15-minute limit with other scanners)",
  "/kina start [label] | stop - farming session",
  "/kina stock add [item link or id] [buy under] [sell at] - e.g. /kina stock add 249428 6s 90s",
  "/kina stock del [item link or id]",
  "/kina kph [number] - default kills per hour for farm ranking",
  "/kina hud - show or hide the farm widget (drag it anywhere)",
  "/kina sound - farm start/stop fanfares on or off",
  "/kina timer [hours] - farm timer, 0 = none (e.g. /kina timer 2)",
  "/kina autoscan - full AH scan when the auction house opens, on or off",
  "/kina tooltip - vendor, auction and disenchant prices on item tooltips, on or off",
  "/kina defriend [skill | off] - count disenchanting as an option when a friend with that Enchanting skill does it for you",
  "/kina minprofit [amount | auto] - the least a trade must make to be worth your time (auto = 2 min of your gold/hour)",
  "/kina roi [percent] - hide rows under this ROI on every tab (same as the Min ROI box)",
  "/kina share [on | off | guild | now | verbose | forget] - pool AH, loot and vendor data with other Kina users in your group",
  "/kina link - Kina's download link, ready to copy",
  "/kina tracker [on | off] - tracker only: track your farms, no group farms or Renown",
  "/kina partner [name | end | ask off] - your Kina Partner: +10% XP and standing together, growing with your bond",
  "/kina reset - put every Kina window back in its default place",
  "/kina forgive [name] - forgive what someone owes you (the oldest debt first)",
  "/kina pp - pickpocketing (badges, pocket data, sharing): /kina pp help for more",
  "/kina pph [number] - picks per hour used for pick-only estimates",
}

-- 2.0.20 (Taylor: "i want /kp to be the kina price command"): /kp opens Prices; /kp copper
-- (or a shift-clicked item) opens it searching for that. Kaydee's Pockets also uses /kp: Taylor
-- chose Kina to have it, so at login Kina takes /kp back (Pockets keeps /pockets).
SLASH_KINAPRICE1 = "/kp"
SlashCmdList.KINAPRICE = function(msg)
  msg = tostring(msg or "")
  msg = msg:gsub("|c%x+|H[^|]+|h%[([^%]]+)%]|h|r", "%1"):gsub("^%s+", ""):gsub("%s+$", "")
  if not C.Prices then return end
  if msg ~= "" then C.Prices.Open(msg) else C.Prices.Toggle() end
end
local function claimKP()
  for i = 1, 9 do
    local k = "SLASH_KAYDEESPOCKETS" .. i
    if _G[k] and tostring(_G[k]):lower() == "/kp" then _G[k] = "/pockets" end
  end
  if type(hash_SlashCmdList) == "table" then hash_SlashCmdList["/KP"] = SlashCmdList.KINAPRICE; hash_SlashCmdList["/kp"] = nil end
  SLASH_KINAPRICE1 = "/kp"
end
C.On("PLAYER_LOGIN", function() pcall(claimKP); if C.After then C.After(5, function() pcall(claimKP) end) end end)

SLASH_KINA1 = "/kina"
SLASH_KINA2 = "/ksc" -- old name, still works
SLASH_KINA3 = "/k" -- 2.1.12 (Taylor: "why doesn't /k open kina")
SlashCmdList.KINA = function(msg)
  msg = msg or ""
  local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then C.Toggle()
  elseif (cmd == "bags" or cmd == "farms" or cmd == "deals" or cmd == "vendor" or cmd == "crafts" or cmd == "favor"
      or cmd == "track" or cmd == "ledger" or cmd == "session") and rest == "" then
    C.Toggle(cmd:sub(1, 1):upper() .. cmd:sub(2))
  elseif cmd == "gather" and C.GatherPicker then -- 2.5.54: Kina Gathering Nodes
    C.GatherPicker.Open(rest == "ores" and "ores" or (rest == "herbs" and "herbs" or nil))
  elseif cmd == "fanfare" and C.Pets and C.Pets.LevelUp then -- 2.5.53: see the Scarlet track fanfare
    C.Pets.LevelUp(tonumber(rest) or math.max(1, C.Pets.Level()))
  elseif cmd == "export" and C.Sync then -- 2.3.0: your progress, to carry to your other PC
    C.Sync.ShowExport()
  elseif cmd == "import" and C.Sync then
    if rest ~= "" then
      local ok, why = C.Sync.ImportCode(rest)
      if not ok then C.Print("|cffff8040Kina sync:|r " .. tostring(why)) end
    else C.Sync.ShowImport() end
  elseif cmd == "sync" and C.Sync then
    if rest:lower() == "undo" then C.Sync.Undo()
    else
      C.Print("Kina sync (/kina export, /kina import, /kina sync undo):")
      for _, l in ipairs(C.Sync.Status()) do C.Print("  " .. l) end
    end
  elseif cmd == "keep" then -- 2.1.14: never auto-sell this item (again to undo)
    local id = C.ItemIDFromLink(rest) or tonumber(rest)
    if not (id and C.AutoSell) then C.Print("/kina keep <shift-click an item>: auto-sell never sells it (again to undo).")
    else
      local now = not C.AutoSell.Kept(id)
      C.AutoSell.Keep(id, now)
      C.Print((now and "kept: auto-sell won't sell " or "auto-sell may sell ") .. (rest ~= "" and rest or ("item " .. id)) .. " again" .. (now and "" or "."))
    end
  elseif cmd == "route" then -- 2.1.14: /kina route stop (2.2.1 QA: "/kina stop" stops your farm, as always)
    if C.Route and C.Route.Stop("stopped") then C.Print("route ended.") else C.Print("no route running.") end
  elseif cmd == "stock" and rest == "" then C.Toggle("Track")
  elseif cmd == "track" then
    local id = C.ItemIDFromLink(rest) or tonumber(rest)
    if id then C.ToggleTrack(id); C.Refresh() end
  elseif cmd == "auto" then
    C.settings.autoOpen = (C.settings.autoOpen == false)
    C.Print("open with the auction house: " .. (C.settings.autoOpen and "on" or "off"))
  elseif cmd == "scan" then C.StartScanLoop()
  elseif cmd == "selftest" or cmd == "test" then if C.SelfTest then C.SelfTest.Run() end
  elseif cmd == "forgive" then
    local want = rest ~= "" and rest:lower() or nil
    local hit
    for _, d in ipairs(C.Debts()) do
      if d.dir == "owed" and not d.topup and (not want or tostring(d.who):lower():find(want, 1, true) == 1) then hit = d; break end
    end
    if hit then C.Forgive(hit) else C.Print(want and ("nobody called " .. rest .. " owes you anything.") or "nobody owes you anything.") end
  elseif cmd == "start" then C.StartSession(rest ~= "" and rest or nil)
  elseif cmd == "stop" then C.StopSession()
  elseif cmd == "kph" then
    local n = tonumber(rest); if n and n > 0 then C.settings.killsPerHour = n; C.Print("default kills/hour = " .. n) end
  elseif cmd == "hud" or cmd == "widget" then C.ShowWidget(not C.settings.hudShown)
  elseif cmd == "profile" then
    local who = rest ~= "" and rest or (UnitName and UnitName("target"))
    if C.Profile then C.Profile.Show(who) end
  elseif cmd == "tour" or cmd == "welcome" then if C.Tour then C.Tour.Start(rest ~= "" and rest or nil) end
  elseif cmd == "help" or cmd == "rules" then C.Toggle("Help")
  elseif cmd == "pardon" then if C.Rules then C.Rules.OfferPardon() end
  elseif cmd == "share" then if C.Mentor then C.Mentor.Share(); C.Mentor.CopyBox() end
  elseif cmd == "link" then if C.Mentor then C.Mentor.CopyBox() end
  elseif cmd == "feedback" and rest and rest:lower():match("^check") or cmd == "fbcheck" then
    -- 2.1.14 (Scàrlet's feedback never arrived): what feedback is waiting on, in plain words
    if C.Feedback and C.Feedback.Check then C.Feedback.Check() end
  elseif cmd == "feedback" then C.Toggle("Help"); if C.ShowHelpTopic then C.ShowHelpTopic("Feedback") end
  elseif cmd == "net" or cmd == "network" or cmd == "log" then if C.NetLogUI then C.NetLogUI.Toggle() end
  elseif cmd == "craftcheck" and C.CraftPrices then C.CraftPrices.Check()
  elseif cmd == "batches" and C.Batches then C.Batches.Open() -- 2.5.8
  elseif cmd == "mailcheck" and C.MailCheck then C.MailCheck() -- 2.5.10
  elseif cmd == "prices" or cmd == "ah" or cmd == "price" then if C.Prices then C.Prices.Toggle() end
  elseif cmd == "grant" then
    -- /kina grant <name> <amount> <reason>  (a "quoted name" can have a space)
    local who, rest2 = rest:match('^"([^"]+)"%s*(.*)$')
    if not who then who, rest2 = rest:match("^(%S+)%s*(.*)$") end
    local amt, why = (rest2 or ""):match("^(%d+)%s*(.*)$")
    if C.Grant then C.Grant.Send(who, amt, why or "") end
  elseif cmd == "recap" then
    local ok, e = pcall(C.Progress.ShowLastRecap)
    if not ok then C.Print("|cffff8060recap failed: " .. tostring(e) .. "|r") end
  elseif cmd == "pad" or cmd == "controller" then if C.Pad then C.Pad.Report() end
  elseif cmd == "blocked" then
    local b = C.db.blocked or {}
    if #b == 0 then C.Print("no blocked actions recorded.") end
    for i, x in ipairs(b) do C.Print(string.format("%d. %s  %s (v%s)", i, date and date("%m/%d %H:%M", x.t) or "", x.fn, x.v or "?")) end
  elseif cmd == "mentor" then if C.Mentor then C.Mentor.ShowPicker() end
  elseif cmd == "tracker" then
    -- 0.9.20: /kina tracker [on | off]
    local a = rest:lower()
    if a == "on" then C.SetTrackOnly(true) elseif a == "off" then C.SetTrackOnly(false) else C.SetTrackOnly(not C.TrackOnly()) end
  elseif cmd == "bond" then
    -- 2.1.12: /kina bond 14  (the developer only): set your current partner's bond to that
    -- bonus, to repair a bond lost to a partner mix-up
    local pct = tonumber(rest)
    if not (C.Net and C.Net.IAmDeveloper and C.Net.IAmDeveloper()) then C.Print("Only the developer can set a bond.")
    elseif not (C.Pair and C.Pair.Partner()) then C.Print("You have no Kina Partner right now.")
    elseif not pct or pct < 10 or pct > 20 then C.Print("Usage: /kina bond 14   (a bonus from 10 to 20%)")
    else
      local uid = C.Pair.Partner()
      C.Log("bondset", uid, C.Rep.BondForBonus(pct))
      if C.Rep.Invalidate then pcall(C.Rep.Invalidate) end
      C.Print(string.format("Your bond with %s is now %s (+%d%%).", tostring(C.Pair.PartnerName() or "your partner"),
        C.Rep.BondText(C.Rep.BondOf(uid)), math.floor(C.Rep.PairBonus(C.Rep.BondOf(uid)) * 100 + 0.5)))
      if C.Refresh then pcall(C.Refresh) end
    end
  elseif cmd == "partner" then
    -- 0.9.18: /kina partner [name | end | ask on | ask off]
    local P = C.Pair
    if not P then return end
    local a = rest:lower()
    if a == "end" or a == "off" then P.End()
    elseif a == "ask off" then C.settings.noPairAsk = true; C.Print("Kina won't ask about partnering up when a Kina user joins your party.")
    elseif a == "ask on" then C.settings.noPairAsk = nil; C.Print("Kina will ask about partnering up when a Kina user joins your party.")
    elseif rest ~= "" then P.Ask(rest)
    else C.Print(P.Line()) end
  elseif cmd == "face" then
    -- nudge every 3D portrait up or down on screen: /kina face 10 (up) ... /kina face -10 (down)
    local n = tonumber(rest)
    if n and n >= -60 and n <= 60 then C.settings.facePx = n; C.Print("3D portraits moved " .. n .. " (0 is the default; /reload to see it on open profiles)"); if C.Refresh then C.Refresh() end
    else C.Print("/kina face <number>: moves every 3D portrait up (+) or down (-). 0 is the default. Now " .. tostring(C.settings.facePx or 0)) end
  elseif cmd == "vouch" then
    C.Print("commendations happen in the window that opens when a group farm ends.")
  elseif cmd == "preview" and rest == "commend" then if C.Vouch then C.Vouch.ShowPrompt(true) end
  elseif cmd == "preview" then if C.Toast and C.Toast.Preview then C.Toast.Preview(rest) end
  elseif cmd == "sound" then
    if C.SetVolume then C.SetVolume(C.Volume() > 0 and 0 or 4) else C.settings.farmSound = (C.settings.farmSound == false) end
    C.Print("farm fanfares: " .. (C.settings.farmSound and "on" or "off"))
    if C.settings.farmSound then C.PlayClick() end
    if C.RefreshWidget then C.RefreshWidget() end
  elseif cmd == "timer" then
    local h = tonumber(rest)
    if h and h >= 0 then C.settings.farmPreset = math.floor(h * 3600); C.Print("farm timer: " .. (h > 0 and (h .. "h") or "none")) end
    if C.RefreshWidget then C.RefreshWidget() end
  elseif cmd == "autoscan" then
    C.settings.autoScan = (C.settings.autoScan == false)
    C.Print("keep scanning every 15 min after you click Scan: " .. (C.settings.autoScan and "on" or "off"))
  elseif cmd == "tooltip" or cmd == "tip" then C.ToggleTooltip()
  elseif cmd == "defriend" then
    local n = tonumber(rest)
    if rest == "off" then C.settings.deFriend = nil elseif n then C.settings.deFriend = n end
    C.Print("disenchanter available: " .. (C.DisenchantSkill() and ("Enchanting " .. C.DisenchantSkill()) or "none (disenchant routes hidden)"))
    C.Refresh()
  elseif cmd == "minprofit" then
    if rest == "auto" or rest == "" then C.settings.minProfit = nil else C.settings.minProfit = C.ParseMoney(rest) or (rest == "0" and 0) or C.settings.minProfit end
    C.Print("a trade must clear " .. C.Money(C.Econ.Overhead()) .. (C.settings.minProfit and "" or " (auto: 2 minutes of your gold/hour)"))
    C.Refresh()
  elseif cmd == "roi" then
    C.settings.minROI = tonumber(rest) or 0
    if _G.KinaMinROI then _G.KinaMinROI:SetText(tostring(C.settings.minROI)) end
    C.Print("minimum ROI shown: " .. C.settings.minROI .. "%"); C.Refresh()
  elseif cmd == "share" or cmd == "sync" then C.Share.Command(rest)
  elseif cmd == "reset" then C.ResetWindows()
  elseif cmd == "pp" or cmd == "pockets" then C.Pockets.Command(rest)
  elseif cmd == "pph" then
    local n = tonumber(rest); if n and n > 0 then C.settings.picksPerHour = n; C.Print("picks per hour = " .. n) end
  elseif cmd == "debug" then C.debug = not C.debug; C.Print("debug " .. tostring(C.debug))
  elseif cmd == "stock" then
    local sub, args = rest:match("^(%S+)%s*(.-)$")
    local id = args and (C.ItemIDFromLink(args) or tonumber(args:match("^(%d+)")))
    if sub == "add" and id then
      local after = args:gsub("|c.-|r", ""):gsub("^%d+", "")
      local buy, sell = after:match("(%S+)%s+(%S+)")
      C.db.stock[id] = { buyUnder = C.ParseMoney(buy), sellAt = C.ParseMoney(sell), note = "", added = C.Now() }
      if C.db.stockRemoved then C.db.stockRemoved[id] = nil end
      C.Print("stockpile: added item " .. id)
    elseif sub == "del" and id then
      C.db.stock[id] = nil
      C.db.stockRemoved = C.db.stockRemoved or {}; C.db.stockRemoved[id] = true
      C.Print("stockpile: removed item " .. id)
    else C.Print("usage: /kina stock add [item] [buy under] [sell at]") end
    C.Refresh()
  else
    for _, line in ipairs(help) do C.Print(line) end
  end
end
