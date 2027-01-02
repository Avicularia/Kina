-- Kina
local _, C = ...
local GetNumSkillLines, GetSkillLineInfo = C.GetNumSkillLines, C.GetSkillLineInfo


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



local enteredAt
local function readProfessions()
  local prof, mod = {}, {}
  if GetProfessions and GetProfessionInfo then


    local list, n = { GetProfessions() }, select("#", GetProfessions())
    for i = 1, n do
      local idx = list[i]
      if idx then
        local name, _, rank, _, _, _, _, bonus = GetProfessionInfo(idx)
        if name then prof[name] = rank; mod[name] = tonumber(bonus) or 0 end
      end
    end
  end
  if next(prof) == nil and GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, header, _, rank, _, bonus = GetSkillLineInfo(i)
      if name and not header and rank then prof[name] = rank; mod[name] = tonumber(bonus) or 0 end
    end
  end






  local early = next(prof) == nil and type(C.char.prof) == "table" and next(C.char.prof) ~= nil
    and GetTime and GetTime() - (enteredAt or GetTime()) < 30
  if early and C.After then C.After(8, function() if C.ReadProfessions then C.ReadProfessions() end end) end
  if not early and (next(prof) or (GetProfessions and GetProfessionInfo)) then
    local was = C.char.prof
    C.char.prof = prof; C.char.profMod = mod
    local changed = type(was) ~= "table"
    if not changed then
      for k, v in pairs(prof) do if was[k] ~= v then changed = true end end
      for k in pairs(was) do if prof[k] == nil then changed = true end end
    end
    if changed and C.Hot and C.Hot.Invalidate then C.Hot.Invalidate() end
  end

  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, header, _, rank, _, _, maxRank, line = GetSkillLineInfo(i)
      if name and not header and (line == 633 or name:lower():find("lockpick", 1, true)) then
        C.char.lockpicking = rank; C.char.lockpickingMax = maxRank
      end
    end
  end
  C.char.level = UnitLevel and UnitLevel("player")
  C.char.class = UnitClass and select(2, UnitClass("player"))
end
function C.GatherSkill(prof)
  local base = C.char and C.char.prof and tonumber(C.char.prof[prof])
  if not base then return nil end
  local m = C.char.profMod and tonumber(C.char.profMod[prof]) or 0
  return base + m
end
C.On("PLAYER_LOGIN", readProfessions)
C.On("SKILL_LINES_CHANGED", readProfessions)
C.On("PLAYER_LEVEL_UP", readProfessions)

C.On("CHAT_MSG_SKILL", readProfessions)
C.On("TRADE_SKILL_SHOW", readProfessions)
C.On("LEARNED_SPELL_IN_SKILL_LINE", readProfessions)
C.On("PLAYER_ENTERING_WORLD", function() enteredAt = GetTime and GetTime() or 0; readProfessions() end)
C.ReadProfessions = readProfessions

local help = {
  "/kina - open or close the window",
  "/kina farms | ledger | session - open a tab",
  "/kina shop - your shopping list (it opens with the auction house too)",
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
  "/kina partner [name | end | ask off] - your Kina Partner: +10% Renown together, growing with your bond",
  "/kina reset - put every Kina window back in its default place",
  "/kina pp - pickpocketing: how it stands, and what else /kina pp can do",
  "/kina pph [number] - picks per hour used for pick-only estimates",
}




SLASH_KINAPRICE1 = "/kp"
SlashCmdList.KINAPRICE = function(msg)
  msg = tostring(msg or "")
  msg = msg:gsub("|c%x+|H[^|]+|h%[([^%]]+)%]|h|r", "%1"):gsub("^%s+", ""):gsub("%s+$", "")
  if not C.Prices then return end
  if msg ~= "" then C.Prices.Open(msg) else C.Prices.Toggle() end
end
local function claimKP()
  for name in pairs(SlashCmdList) do
    for i = 1, 9 do
      local k = "SLASH_" .. tostring(name) .. i
      if name ~= "KINAPRICE" and type(_G[k]) == "string" and _G[k]:lower() == "/kp" then _G[k] = "/" .. tostring(name):lower() end
    end
  end
  if type(hash_SlashCmdList) == "table" then hash_SlashCmdList["/KP"] = SlashCmdList.KINAPRICE; hash_SlashCmdList["/kp"] = nil end
  SLASH_KINAPRICE1 = "/kp"
end
C.On("PLAYER_LOGIN", function() pcall(claimKP); if C.After then C.After(5, function() pcall(claimKP) end) end end)

SLASH_KINA1 = "/kina"
SLASH_KINA2 = "/ksc"
SLASH_KINA3 = "/k"
SlashCmdList.KINA = function(msg)
  msg = msg or ""
  local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then C.Toggle()
  elseif (cmd == "farms" or cmd == "ledger" or cmd == "session") and rest == "" then
    C.Toggle(cmd:sub(1, 1):upper() .. cmd:sub(2))
  elseif cmd == "goal" and C.FarmWorth and C.FarmWorth.GoalLines then
    if C.Hot and C.Hot.Invalidate then C.Hot.Invalidate() end
    local ok, lines, g = pcall(C.FarmWorth.GoalLines)
    if not ok then C.Print("goal: " .. tostring(lines)); return end
    for _, l in ipairs(lines) do C.Print("goal: " .. l) end

    local pick = g and (g.consistent or g.jackpot)
    if pick and C.Hot.Waypoint then pcall(C.Hot.Waypoint, pick.r.npc) end
  elseif cmd == "dot" and C.MinimapNodes then
    if rest == "reset" then C.MinimapNodes.DotReset() else C.MinimapNodes.Dot() end
  elseif cmd == "shop" and C.Shop then
    C.Shop.Toggle()
  elseif cmd == "gather" and C.GatherPicker then
    C.GatherPicker.Open(rest == "ores" and "ores" or (rest == "herbs" and "herbs" or nil))
  elseif cmd == "fanfare" and C.Pets and C.Pets.LevelUp then
    C.Pets.LevelUp(tonumber(rest) or math.max(1, C.Pets.Level()))
  elseif cmd == "export" and C.Sync then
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
  elseif cmd == "keep" then
    local id = C.ItemIDFromLink(rest) or tonumber(rest)
    if not (id and C.AutoSell) then C.Print("/kina keep <shift-click an item>: auto-sell never sells it (again to undo).")
    else
      local now = not C.AutoSell.Kept(id)
      C.AutoSell.Keep(id, now)
      C.Print((now and "kept: auto-sell won't sell " or "auto-sell may sell ") .. (rest ~= "" and rest or ("item " .. id)) .. " again" .. (now and "" or "."))
    end
  elseif cmd == "route" then
    if C.Route and C.Route.Stop("stopped") then C.Print("route ended.") else C.Print("no route running.") end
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
    if hit then C.Forgive(hit) end
  elseif cmd == "start" then C.StartSession(rest ~= "" and rest or nil)
  elseif cmd == "stop" then C.StopSession()
  elseif cmd == "continue" then if C.LeaveEnd then C.LeaveEnd.Continue() end
  elseif cmd == "notice" and C.Net and C.Net.IAmDeveloper and C.Net.IAmDeveloper() then
    local N = C.Net
    if rest == "" then
      local n = N.Notice()
      if n then C.Print(string.format("notice up (%dh left): %s", math.ceil((n.exp - C.Now()) / 3600), n.text))
      else C.Print("no notice up. /kina notice <words> (24 hours), /kina notice 3d <words> (1h to 7d), /kina notice clear") end
    elseif rest == "clear" then
      C.Print(N.ClearNotice() and "notice taken down." or "no notice to take down.")
    else
      local num, unit, words = rest:match("^(%d+)([hHdD])%s+(.+)$")
      local secs
      if num then secs = tonumber(num) * ((unit == "d" or unit == "D") and 86400 or 3600); rest = words end
      local ok, n = N.SendNotice(rest, secs)
      if ok then C.Print(string.format("notice sent for %dh: %s", math.floor((n.exp - n.t) / 3600 + 0.5), n.text)) else C.Print("nothing to send.") end
    end
  elseif cmd == "cd" or cmd == "cooldowns" then
    if C.Cooldowns then if rest == "clear" then C.Cooldowns.Clear() else C.Cooldowns.Print() end end
  elseif cmd == "kph" then
    local n = tonumber(rest); if n and n > 0 then C.settings.killsPerHour = n; C.Print("default kills/hour = " .. n) end
  elseif cmd == "hud" or cmd == "widget" then C.ShowWidget(not C.settings.hudShown)
  elseif cmd == "profile" then
    local who = rest ~= "" and rest or (UnitName and UnitName("target"))
    if C.Profile then C.Profile.Show(who) end
  elseif cmd == "setup" then if C.Setup then C.Setup.Open(true) end
  elseif cmd == "overlap" then if C.Setup then C.Setup.Check(true) end
  elseif cmd == "tour" or cmd == "welcome" then if C.Tour then C.Tour.Start(rest ~= "" and rest or nil) end
  elseif cmd == "help" or cmd == "rules" then C.Toggle("Help")
  elseif cmd == "pardon" then if C.Rules then C.Rules.OfferPardon() end
  elseif cmd == "share" then if C.Mentor then C.Mentor.Share(); C.Mentor.CopyBox() end
  elseif cmd == "link" then if C.Mentor then C.Mentor.CopyBox() end
  elseif cmd == "feedback" and rest and rest:lower():match("^check") or cmd == "fbcheck" then

    if C.Feedback and C.Feedback.Check then C.Feedback.Check() end
  elseif cmd == "feedback" then C.Toggle("Help"); if C.ShowHelpTopic then C.ShowHelpTopic("Feedback") end
  elseif cmd == "nt" and C.NetLogUI and C.NetLogUI.NT then C.NetLogUI.NT.Start()
  elseif cmd == "net" or cmd == "network" or cmd == "log" then if C.NetLogUI then C.NetLogUI.Toggle() end
  elseif cmd == "runs" and C.Runs and C.Runs.Tidy then

    if rest == "fix" then
      local n, rows = C.Runs.Tidy()
      if n == 0 then C.Print("your dungeon runs are already whole: nothing to join.") return end
      C.Print(string.format("joined %d pieces back onto the runs they were cut from:", n))
      for i = 1, math.min(6, #rows) do C.Print(string.format("  %s: %d runs before, %d now", rows[i][1], rows[i][2], rows[i][3])) end
      C.Print("|cff7CFC00/kina runs undo|r puts the list back as it was.")
    elseif rest == "undo" then
      C.Print(C.Runs.TidyUndo() and "your dungeon run list is back as it was before /kina runs fix." or "nothing to undo.")
    else C.Print("|cff7CFC00/kina runs fix|r joins dungeon runs an old bug cut into pieces. |cff7CFC00/kina runs undo|r puts the list back.") end
    if C.Widget and C.RefreshWidget then pcall(C.RefreshWidget) end
  elseif cmd == "slow" then

    if rest == "reset" then C.db.slow = nil; C.Print("slow list cleared.") return end
    local s = C.db.slow
    local rows = {}
    for name, e in pairs(type(s) == "table" and type(s.by) == "table" and s.by or {}) do rows[#rows + 1] = { name, e } end
    table.sort(rows, function(a, b) return (a[2].sum or 0) > (b[2].sum or 0) end)
    if #rows == 0 then C.Print("nothing of Kina's has held a frame for " .. C.SLOW_MS .. " ms or more since the list was started.") return end
    C.Print(string.format("Kina's slowest work (held a frame %d ms or more), worst first:", C.SLOW_MS))
    for i = 1, math.min(8, #rows) do
      local e = rows[i][2]
      C.Print(string.format("  %s: %d times, longest %d ms, %d ms in all", rows[i][1], e.n or 0, e.max or 0, e.sum or 0))
    end
  elseif cmd == "craftcheck" and C.CraftPrices then C.CraftPrices.Check()
  elseif cmd == "batches" and C.Batches then C.Batches.Open()
  elseif cmd == "mailcheck" and C.MailCheck then C.MailCheck()
  elseif cmd == "prices" or cmd == "ah" or cmd == "price" then if C.Prices then C.Prices.Toggle() end
  elseif cmd == "grant" then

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

    local a = rest:lower()
    if a == "on" then C.SetTrackOnly(true) elseif a == "off" then C.SetTrackOnly(false) else C.SetTrackOnly(not C.TrackOnly()) end
  elseif cmd == "bond" then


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

    local P = C.Pair
    if not P then return end
    local a = rest:lower()
    if a == "end" or a == "off" then P.End()
    elseif a == "ask off" then C.settings.noPairAsk = true; C.Print("Kina won't ask about partnering up when a Kina user joins your party.")
    elseif a == "ask on" then C.settings.noPairAsk = nil; C.Print("Kina will ask about partnering up when a Kina user joins your party.")
    elseif rest ~= "" then P.Ask(rest)
    else C.Print(P.Line()) end
  elseif cmd == "face" then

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
