-- Kina




local _, C = ...
local T = {}
C.SelfTest = T

local PREFIX = "KinaTest"
local function reg() if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end end
reg()
local function send(msg, ch, target)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  if ch == "WHISPER" and not (C.CanWhisper and C.CanWhisper(target)) then return false end
  local ok, r = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, ch, target)
  return ok and r ~= false
end
local function me() return UnitName and UnitName("player") end


local NEEDS = {
  { "C_ChatInfo.SendAddonMessage", "sharing with other Kina users" },
  { "GetServerTime", "the farm log and Kina level" },
  { "IsInGroup", "shared farms" }, { "GetNumGroupMembers", "shared farms" },
  { "InitiateTrade", "the Pay button" }, { "SetTradeMoney", "the Pay button putting the money in" },
  { "AcceptTrade", "the Accept popup" }, { "GetPlayerTradeMoney", "seeing what a trade paid" },
  { "GetTargetTradeMoney", "seeing what a trade paid" },
  { "SendMail", "paying by mail" }, { "SetSendMailMoney", "paying by mail" },
  { "GetInboxHeaderInfo", "seeing money mail" }, { "GetInboxNumItems", "seeing money mail" },
  { "GetNumLootItems", "loot tracking" }, { "GetLootSlotLink", "loot tracking" }, { "GetLootSourceInfo", "which mob dropped what" },
  { "C_Container.GetContainerNumSlots", "counting your bags" }, { "C_Container.GetContainerItemInfo", "counting your bags" },
  { "UnitIsDead", "kill counting" }, { "UnitIsTapDenied", "kill counting (other players' mobs)" },
  { "StaticPopup_Show", "Kina's popups (invites, Accept)" },
  { "C_Spell.GetSpellInfo", "knowing when you mine, herb, skin, fish or disenchant" },
  { "C_Item.GetItemInfo", "item names and prices" },
}
local function exists(path)
  local t, k = path:match("^([%w_]+)%.([%w_]+)$")
  if t then local tab = _G[t]; return type(tab) == "table" and type(tab[k]) == "function" end
  return type(_G[path]) == "function"
end

local pongs, selfPing
local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(_, _, prefix, msg, channel, from)
  if prefix ~= PREFIX or type(msg) ~= "string" then return end
  local kind, rest = msg:match("^(%a+)|?(.*)$")
  if C.Heard then C.Heard(from) end
  if kind == "ping" then
    local short = from and from:match("^[^%-]+")
    if short == me() then if selfPing then selfPing.back = GetTime() end; return end

    send("pong|" .. tostring(((C.Update and C.Update.Announced and C.Update.Announced()) or C.version)), "WHISPER", from)
  elseif kind == "pong" and pongs then
    pongs[(from and from:match("^[^%-]+")) or "?"] = rest ~= "" and rest or "?"
  end
end)

local function line(state, text)
  local col = state == "PASS" and "|cff7CFC00" or (state == "WARN" and "|cffffc54a" or "|cffff4040")
  C.Print(col .. state .. "|r " .. text)
  return { state, text }
end






function T.Box(f, scale)
  if not (f and f.GetLeft) then return nil end
  if f.IsShown and not f:IsShown() then return nil end
  local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
  local e = (f.GetEffectiveScale and f:GetEffectiveScale()) or scale
  if not (l and r and t and b and e) then return nil end
  return { l = l * e, r = r * e, t = t * e, b = b * e }
end

function T.BarChecks(bx)
  local out = {}
  local function put(ok, text, off) out[#out + 1] = { ok and "PASS" or "WARN", "screen: " .. ((not ok and off) or text) } end
  local bar = bx and bx.bar
  if not bar then return { { "WARN", "screen: the bar gave no position, so it was not measured" } } end
  local H = bar.t - bar.b

  local cap, top, bot, sl = H * 13 / 82, bar.t - H * 14 / 82, bar.b + H * 17 / 82, math.max(0.75, H * 0.03)
  if bx.screen then
    put(bar.l >= -sl and bar.b >= -sl and bar.r <= bx.screen.w + sl and bar.t <= bx.screen.h + sl, "the whole bar is on the screen",
      string.format("part of the bar is off the screen (left %.1f, right %.1f of %.1f, bottom %.1f, top %.1f of %.1f)", bar.l, bar.r, bx.screen.w, bar.b, bar.t, bx.screen.h))
  end
  local ps = {}
  for _, p in ipairs(bx.pieces or {}) do ps[#ps + 1] = p end
  table.sort(ps, function(a, b) return a.box.l < b.box.l end)
  local bad, last = {}, nil
  for _, p in ipairs(ps) do
    local q = p.box
    if q.t > top + sl or q.b < bot - sl then bad[#bad + 1] = string.format("%s reaches a rim (by %.1f)", p.name, math.max(q.t - top, bot - q.b)) end
    if q.l < bar.l + cap - sl or q.r > bar.r - cap + sl then bad[#bad + 1] = string.format("%s crosses an end border (by %.1f)", p.name, math.max(bar.l + cap - q.l, q.r - (bar.r - cap))) end
    if last and q.l < last.box.r - sl then bad[#bad + 1] = string.format("%s overlaps %s (by %.1f)", p.name, last.name, last.box.r - q.l) end
    last = p
  end
  if #ps == 0 then put(false, "none of the bar's pieces gave a position")
  else put(#bad == 0, #bad == 0 and (#ps .. " bar pieces sit inside the border with none overlapping") or ("bar: " .. table.concat(bad, "; "))) end
  local a, x = bx.back, bx.x
  if a and x then
    local ok = math.abs((a.r - a.l) - (x.r - x.l)) <= sl and math.abs((a.t - a.b) - (x.t - x.b)) <= sl
      and math.abs((a.t + a.b) - (x.t + x.b)) / 2 <= sl and (x.l - a.r) >= -sl and (x.l - a.r) <= H * 0.3
    put(ok, ok and "the bar's arrow is the size of the X, level with it, a small gap apart"
      or string.format("the bar's arrow is %.1f x %.1f, the X %.1f x %.1f, gap %.1f, %.1f off level", a.r - a.l, a.t - a.b, x.r - x.l, x.t - x.b, x.l - a.r, ((a.t + a.b) - (x.t + x.b)) / 2))
  end
  if bx.coin and bx.go then
    local left, right = bx.coin.l - (bar.l + cap), bx.go.l - bx.coin.r
    put(math.abs(left - right) <= 2 * sl, string.format("the coin has %.1f on its left and %.1f on its right", left, right))
  end
  if bx.grip then
    local g = bx.grip
    local gs = sl + (g.r - g.l) / 3
    put(g.l >= bar.l - gs and g.r <= bar.r + gs and g.b >= bar.b - gs and g.t <= bar.t + gs, "the size knob sits on the bar, on its " .. (bx.gripTop and "top" or "bottom") .. " right corner",
      string.format("the size knob is off the bar (by %.1f)", math.max(bar.l - g.l, g.r - bar.r, bar.b - g.b, g.t - bar.t)))
  end
  if bx.deco and bx.screen then
    put(bx.deco.b >= -sl and bx.deco.t <= bx.screen.h + sl, "the corner decoration (" .. (bx.decoLow and "bottom" or "top") .. " left) is not cut off by the screen",
      string.format("the corner decoration (%s left) is cut off by the screen by %.1f; the bar's top is %.1f below the screen's top", bx.decoLow and "bottom" or "top", math.max(-bx.deco.b, bx.deco.t - bx.screen.h), bx.screen.h - bar.t))
  end
  return out
end
function T.BarBoxes()
  local bar = C.Widget and C.Widget.Bar and C.Widget.Bar()
  if not (bar and bar.IsShown and bar:IsShown()) then return nil end
  local bx = { bar = T.Box(bar), pieces = {} }
  local e = bar.GetEffectiveScale and bar:GetEffectiveScale()
  local function piece(name, f) local q = T.Box(f, e); if q then bx.pieces[#bx.pieces + 1] = { name = name, box = q } end; return q end
  bx.coin = piece("the coin", bar.coin); bx.go = piece("Start / Stop", bar.go); piece("the pause button", bar.pause)
  piece("LOOTED", bar.cLoot); piece("PARTY", bar.cParty); piece("PER HOUR", bar.cRate); piece("TIME", bar.cTime); piece("FPS / MS", bar.cPerf)
  if C.Fly and C.Fly.Shown and C.Fly.HostOf and C.Fly.HostOf() == bar then
    for _, kb in ipairs(C.Fly.Shown()) do piece("the " .. kb[1] .. " button", kb[2]) end
  end
  bx.back = piece("the arrow", bar.back); bx.x = piece("the X", bar.x)
  bx.grip, bx.gripTop = T.Box(bar.grip, e), bar.gripTop
  bx.deco, bx.decoLow = T.Box(bar.deco, e), bar.decoLow
  local ue = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  if UIParent.GetWidth and UIParent:GetWidth() then bx.screen = { w = UIParent:GetWidth() * ue, h = UIParent:GetHeight() * ue } end
  return bx
end

function T.StepButton()
  local W = C.Widget
  if not W then return nil end
  local bar, bare = W.Bar and W.Bar(), W.Bare and W.Bare()
  if bar and bar.IsShown and bar:IsShown() then return bar.back, "the bar", bar end
  if bare and bare.IsShown and bare:IsShown() then return bare.back, "numbers only", bare end
  local m = W.miniArt
  if m and m.IsVisible and m:IsVisible() then return m, (C.WidgetCompact and C.WidgetCompact()) and "compact" or "full", m:GetParent() end
  return nil
end

function T.Steps(add)
  local b, name, form = T.StepButton()
  if not b then add("WARN", "screen: the widget is hidden, so its forms were not measured (show it and run this again)"); return end
  local began = name
  local home = T.Box(form)
  local prev, prevName, bad, seen, barDone = C.Widget.Spot(b), name, {}, 0, false



  local ue = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  local sw, sh = (UIParent.GetWidth and UIParent:GetWidth() or 0) * ue, (UIParent.GetHeight and UIParent:GetHeight() or 0) * ue
  local function atEdge(q) local m = 30 * ue; return q and sw > 0 and (q.l <= m or q.b <= m or q.r >= sw - m or q.t >= sh - m) end
  local kept = {}
  local function onBar() if not barDone then barDone = true; for _, r in ipairs(T.BarChecks(T.BarBoxes())) do add(r[1], r[2]) end end end
  if name == "the bar" then onBar() end
  for _ = 1, 4 do
    local click = b.GetScript and b:GetScript("OnClick")
    if not click then bad[#bad + 1] = prevName .. " has no step button to click"; break end
    click(b, "LeftButton")
    b, name, form = T.StepButton()
    if not b then bad[#bad + 1] = "nothing showed after " .. prevName; break end
    local s = C.Widget.Spot(b)
    if prev and s then
      seen = seen + 1
      local d = math.max(math.abs(s[1] - prev[1]), math.abs(s[2] - prev[2]))
      if d > 1.5 and atEdge(T.Box(form)) then kept[#kept + 1] = string.format("%s moved %.1f", name, d)
      elseif d > 1.5 then bad[#bad + 1] = string.format("on %s the arrow is %.1f from where it was on %s", name, d, prevName) end
      if math.abs(s[3] - prev[3]) > 1 then bad[#bad + 1] = string.format("on %s the arrow is %.1f wide, on %s it was %.1f", name, s[3], prevName, prev[3]) end
    end
    if name == "the bar" then onBar() end
    if name == "numbers only" then
      local fb, cb, ab = T.Box(form), T.Box(form.coin), T.Box(form.back)
      if fb and cb and ab then
        local okN = cb.l >= fb.l - 1 and cb.t <= fb.t + 1 and ab.r <= fb.r + 1 and cb.r <= ab.l
        add(okN and "PASS" or "WARN", okN and "screen: numbers only has its coin at the start of the top line and its arrow at the end" or string.format("screen: on numbers only: coin %.1f..%.1f, arrow %.1f..%.1f, its box %.1f..%.1f, coin top %.1f, box top %.1f", cb.l, cb.r, ab.l, ab.r, fb.l, fb.r, cb.t, fb.t))
      end
    end
    prev, prevName = s, name
  end
  if #kept > 0 then add("PASS", "screen: by the screen's edge a form that would hang off it is kept on the screen, and its arrow moves with it (" .. table.concat(kept, ", ") .. "). Run this with the widget mid screen to measure the arrow itself") end
  if #bad > 0 then add("WARN", "screen: " .. table.concat(bad, "; "))
  elseif #kept > 0 then
  elseif seen == 0 then add("WARN", "screen: this client gave no positions, so the widget's forms were not measured")
  else add("PASS", "screen: the step arrow stayed under the mouse, the same size, through all four widget forms") end
  local back = T.Box(form)
  if name ~= began then add("WARN", "screen: four clicks ended on " .. tostring(name) .. ", not back on " .. tostring(began))
  elseif home and back then
    local d = math.max(math.abs(home.r - back.r), math.abs(home.t - back.t))
    if d > 1.5 and #kept > 0 then add("PASS", string.format("screen: the widget ended %.1f from where it started, because a form was kept on the screen on the way round", d))
    else add(d <= 1.5 and "PASS" or "WARN", d <= 1.5 and "screen: four clicks bring the widget back to where it started" or string.format("screen: after four clicks the widget is %.1f from where it started", d)) end
  end
end

function T.Enchants(add)
  local A = C.AutoSell
  if not (A and A.EnchantOf and A.List and C.PlayerBags) then return end
  local ench, blind = 0, 0
  for _, bag in ipairs(C.PlayerBags()) do
    local n = (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)) or 0
    for slot = 1, n do
      local has = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
      if has then
        local e = A.EnchantOf(bag, slot)
        if e == nil then blind = blind + 1 elseif e ~= 0 then ench = ench + 1 end
      end
    end
  end
  local list = A.List(1000)
  local wrong = 0
  for _, x in ipairs(list) do if A.EnchantOf(x.bag, x.slot) ~= 0 then wrong = wrong + 1 end end
  if wrong > 0 then add("FAIL", "auto-sell: " .. wrong .. " enchanted item(s) are on its sell list")
  elseif ench > 0 then add("PASS", string.format("auto-sell: it sees %d enchanted item(s) in your bags and none is on its sell list (%d plain item(s) would sell)", ench, #list))
  else add("WARN", "auto-sell: no enchanted item in your bags to check against (carry one and run this again)") end
  if blind > 0 then add("WARN", "auto-sell: " .. blind .. " bag item(s) gave no link just now; it leaves those alone") end
end

function T.Links(add)
  local names = {}
  for k in pairs(C.linkPriceHooks or {}) do names[#names + 1] = k end
  table.sort(names)
  local ls = C.linkStats or { priced = 0, noPrice = 0, noBox = 0 }
  local text = string.format("shift-click price: listening on %s; this sitting %d got a price, %d had no price to add, %d found no chat line",
    #names > 0 and table.concat(names, ", ") or "nothing", ls.priced or 0, ls.noPrice or 0, ls.noBox or 0) .. (ls.last and ("; last: " .. ls.last) or "")
  add((#names > 0) and ((ls.priced or 0) > 0 and "PASS" or "WARN") or "FAIL", text)
end

function T.Run()
  local out = {}
  local function add(state, text) out[#out + 1] = line(state, text) end
  C.Print("|cffffc54aself-test|r (version " .. tostring(C.version) .. ")")

  local missing = {}
  for _, n in ipairs(NEEDS) do if not exists(n[1]) then missing[#missing + 1] = n[1] .. " (" .. n[2] .. ")" end end
  if #missing == 0 then add("PASS", "all " .. #NEEDS .. " game functions Kina needs are there")
  else
    for _, m in ipairs(missing) do

      if m:find("^SetTradeMoney") and MoneyInputFrame_SetCopper then
        add("WARN", "SetTradeMoney is gone on this client: Pay opens the trade and tells you the exact amount to type; Kina offers Accept once it matches")
      else add("FAIL", "missing: " .. m) end
    end
  end
  if not ERR_TRADE_COMPLETE then add("WARN", "the game has no 'trade complete' text: trades are read from the gold that moved")
  else add("PASS", "trade complete text: \"" .. tostring(ERR_TRADE_COMPLETE) .. "\"") end

  local ok, bad; if C.EventLog then ok, bad = C.EventLog.Verify() end
  if ok then add("PASS", string.format("event log checks out (%d lines)", #(C.db.log and C.db.log.lines or {})))
  else add("FAIL", "event log broken at line " .. tostring(bad) .. " (Renown counts as 0)") end
  if C.dataRepaired then add("WARN", "saved data was damaged and cleaned up at login (" .. C.dataRepaired .. " entries" ..
    ((C.repairPaths and C.repairPaths[1]) and (": " .. C.repairPaths[1]) or "") .. ")") end
  local m = C.Rep and C.Rep.Mine()
  if m then add("PASS", string.format("Kina level %s, %d XP; data sharing %s", C.Rep.Roman(m.level), m.xp, (C.ShareData and C.ShareData()) and "on" or "OFF (paused)")) end

  local st = C.db.tradeStats
  if type(st) == "table" and ((st.complete or 0) + (st.missed or 0)) > 0 then
    if (st.missed or 0) > 0 then
      add("WARN", string.format("%d trade(s) finished without the 'complete' message (settled from the gold instead); last messages: %s",
        st.missed, table.concat(st.msgs or {}, " / ")))
    else add("PASS", string.format("%d trade(s) seen completing normally", st.complete)) end
  else add("WARN", "no trade seen yet: trade a partner 1 copper, then run the self-test again") end

  local blocked = C.db.blocked or {}



  local vAt = {}
  for _, r in ipairs(blocked) do if r.v and r.t then vAt[r.t] = r.v end end
  local mine, old, said = 0, 0, {}
  for _, r in ipairs(blocked) do
    local v = r.v or (r.t and vAt[r.t])
    if v == C.version then
      if not said[r.t or 0] then
        said[r.t or 0] = true; mine = mine + 1
        if mine <= 3 then add("FAIL", "blocked by the game in this version: " .. tostring(r.func or r.fn) .. " (" .. tostring(r.stage or r.ev) .. ")") end
      end
    else old = old + 1 end
  end
  if mine == 0 then add("PASS", "the game hasn't blocked anything Kina did in this version" .. (old > 0 and " (older versions' records are kept in your saved data)" or "")) end
  local errs = C.db.errlog or {}
  local mine = 0
  for _, e in ipairs(errs) do if e.v == C.version then mine = mine + 1 end end
  if mine == 0 then add("PASS", "no errors caught in this version")
  else add("FAIL", mine .. " error(s) caught in this version (they're in your saved data)") end

  for _, fn in ipairs({ T.Steps, T.Enchants, T.Links }) do
    local ok, err = pcall(fn, add)
    if not ok then add("WARN", "a measuring check stopped early: " .. tostring(err)) end
  end

  selfPing = { at = GetTime() }


  local function try(ch, target)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false, "no SendAddonMessage" end
    local ok, r = pcall(C_ChatInfo.SendAddonMessage, PREFIX, "ping", ch, target)
    if not ok then return false, "error: " .. tostring(r) end
    if r == false then return false, "refused" end
    if type(r) == "number" and r ~= 0 then return false, "result " .. r .. (r == 3 and " (sending too fast)" or "") end
    return true
  end
  local sent, whySelf = try("WHISPER", me())
  pongs = {}
  local g = IsInGroup and IsInGroup() and ((IsInRaid and IsInRaid()) and "RAID" or "PARTY") or nil
  local sentG, whyG
  if g then sentG, whyG = try(g) end
  if not sent and not sentG then add("FAIL", "couldn't send an addon message (to yourself: " .. tostring(whySelf) .. (g and ("; to your group: " .. tostring(whyG)) or "") .. ")")
  elseif not sent then add("WARN", "an addon message to yourself wasn't sent (" .. tostring(whySelf) .. "); the one to your group was") end
  sent = sent or sentG
  C.After(3, function()
    local res = {}
    if sent then
      if selfPing.back then res[#res + 1] = line("PASS", string.format("addon messages work (%.1f s)", selfPing.back - selfPing.at))
      elseif next(pongs or {}) then

        res[#res + 1] = line("PASS", "addon messages work (your group answered; this client doesn't echo messages to yourself)")
      else res[#res + 1] = line("WARN", "an addon message to yourself never came back (normal on WoW Forever: join a group and run this again)") end
    end
    if g then
      local names = {}
      for who, v in pairs(pongs) do
        local stale = v ~= tostring(((C.Update and C.Update.Announced and C.Update.Announced()) or C.version))
        names[#names + 1] = who .. " " .. v .. (stale and " (different version)" or "")
      end
      table.sort(names)
      if #names > 0 then res[#res + 1] = line("PASS", "Kina in your group answered: " .. table.concat(names, ", "))
      else res[#res + 1] = line("WARN", "nobody in your group answered (no other Kina, or messages aren't getting through)") end
    end
    for _, r in ipairs(res) do out[#out + 1] = r end
    C.db.selftest = { t = C.Now(), v = C.version, lines = out }
    local fails = 0
    for _, r in ipairs(out) do if r[1] == "FAIL" then fails = fails + 1 end end
    C.Print(fails == 0 and "|cff7CFC00self-test done: nothing failed.|r" or ("|cffff4040self-test done: " .. fails .. " failed.|r"))
  end)
  return out
end
