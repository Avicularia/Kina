local _, C = ...
-- Kina: the profession window's own tour (2.5.22).
-- Taylor: "Set up a Kina Tour button on the profession screen up top on the right side within the
-- window that walks people intuitively through the profession pricing we put in, they should be
-- able to expertly utilize it like i have to make currency."
-- A "Kina Tour" button sits at the top right of any profession window Kina prices. It runs the
-- tour engine (Tour.lua) with the steps below: each lights up the real part of the window (the
-- recipe list, a reagent's price, the Sell line...) for the recipe you have selected, and a step
-- whose part isn't on screen (no batches yet, say) is passed over.
local CP = C.CraftPrices
local T = C.Tour
if not (CP and T) then return end
local G, GR, GN, RD, YL, PU, PK, BL, CR = "|cffffc54a", "|cff9d9d9d", "|cff7cfc00", "|cffff6a5a", "|cffffd000",
  "|cffb48cff", "|cffff8cc8", "|cff6ab0ff", "|cfff5d76e"

local function part(a, b)
  return function()
    local p = CP.parts or {}
    return p[a], b and p[b] or nil
  end
end
local function missing(a)
  return function()
    local f = (CP.parts or {})[a]
    if not f then return true end
    if f.IsShown then return not f:IsShown() end
    return false
  end
end
local function window() return (CP.parts or {}).window end
local function failN() return (C.settings and C.settings.failedDeposits) or 5 end

CP.TOUR = {
  { id = "cp-hello", title = "Kina on your profession window",
    body = "Kina prices every recipe on this window from " .. G .. "live auction prices|r, so you can see what makes money "
      .. "before you spend a copper.\n\n"
      .. "This tour walks through the recipe you have selected: the list, the reagents, the cost to make, the sell price, "
      .. "the verdict, and how to tell a real profit from a trap.\n\n"
      .. GR .. "Tip: pick a recipe you're thinking of crafting before you start. About two minutes.|r",
    target = window, side = "RIGHT" },

  { id = "cp-fresh", title = "Fresh prices first",
    body = "Every number here is only as good as the last scan. Kina scans the auction house " .. G .. "while you have it open|r, "
      .. "and other Kina users share theirs.\n\n"
      .. "Before a crafting session, open the auction house for a minute. Prices that move fast (raid explosives, new "
      .. "content) can change a lot in a few hours.",
    rules = "- Kina keeps every price on this window fresh from the network while it's open. Nothing listed right now: the last price seen, tagged " .. GR .. "AH · last seen|r (a " .. GN .. "~|r before the profit). Never listed anywhere: " .. GR .. "Never listed|r.\n"
      .. "- Booty Bay prices count only for " .. G .. "30 minutes|r after a scan there.",
    target = window, side = "RIGHT" },

  { id = "cp-list", title = "The recipe list: what makes money",
    body = "Each recipe has a tag at the end of its line:\n\n"
      .. GN .. "+30s 36c|r  profit on each one after the AH's cut\n"
      .. GR .. "Loss 2g 90s|r  you'd lose this much selling it (or it's cheaper bought ready)\n"
      .. GR .. "No sale / Never listed|r  nobody is buying, or it has never been on the AH\n"
      .. GN .. "~+30s|r  priced from the last time it was listed\n\n"
      .. "Scroll the list for the " .. GN .. "green|r ones.",
    target = part("list_sell", nil), skip = missing("list_sell"), side = "LEFT" },
  { id = "cp-list2", title = "The recipe list: what makes money",
    body = "Each recipe has a tag at the end of its line:\n\n"
      .. GN .. "+30s 36c|r  profit on each one after the AH's cut\n"
      .. GR .. "Loss|r, " .. GR .. "No sale|r, " .. GR .. "Never listed|r  don't craft it to sell\n\n"
      .. "Scroll the list and look for the " .. GN .. "green|r ones.",
    target = part("list", nil), skip = function() local p = CP.parts or {}; return p.list_sell ~= nil or not p.list end, side = "LEFT" },

  { id = "cp-reag", title = "Each reagent's price and where",
    body = "Beside each reagent: what it costs and where that price comes from.\n\n"
      .. PU .. "AH · SW/IF|r  your own auction house\n"
      .. PK .. "AH · BB/GZ|r  Booty Bay (the neutral auction house)\n"
      .. BL .. "Vendor|r  sold by a vendor\n"
      .. CR .. "Craft|r  cheaper to make it yourself with a blueprint you know\n\n"
      .. "Kina always takes the " .. G .. "cheapest|r way. " .. G .. "Click a price|r to see its graph.",
    target = part("reagTag", "reag"), skip = missing("reagTag"), side = "RIGHT" },

  { id = "cp-cost", title = "Cost to make",
    body = "What one craft costs, with every reagent bought (or crafted) the cheapest way.\n\n"
      .. "When a reagent is cheaper to craft, the grey line under it says so: " .. GR .. "Solid Blasting Powder: craft it for 2s 60c (buy 4s 57c)|r. "
      .. "That's real money: crafting your own parts can double your profit, but each one is another craft, so weigh it against your time.",
    target = part("cost", "cost2"), skip = missing("cost"), side = "RIGHT" },

  { id = "cp-sell", title = "Sell: the real auction price now",
    body = "The " .. G .. "cheapest listing right now|r: what you'd be listing against. The colour is how much it moved in the last day:\n\n"
      .. GN .. "green|r  steady (within 15%)\n" .. YL .. "yellow|r  moved over 15%\n" .. RD .. "red|r  moved over 50%: a spike or a crash\n\n"
      .. "A second line shows Booty Bay when that's better and freshly scanned, and " .. BL .. "Vendor pays|r when a vendor beats the AH.",
    rules = "- Yellow or red: open the graph before you craft. A one-day spike is a trap: by the time yours are listed, it's gone.\n"
      .. "- A lone cheap " .. G .. "bait|r listing doesn't set the price: the tooltip says when Kina skipped one.",
    target = part("sell", "sell2"), skip = missing("sell"), side = "RIGHT" },

  { id = "cp-graph", title = "The price graph",
    body = G .. "Click the recipe's name|r (or any price) to open its graph beside the window: " .. G .. "Hour|r, " .. G .. "Day|r and " .. G .. "Week|r views, "
      .. "up to 90 days back. The product's graph shows your cost to make as a line.\n\n"
      .. "Use it to answer one question: " .. G .. "is today's price normal?|r If the week sat at 30s and today says 95s, "
      .. "craft for 30s, not 95s.",
    target = part("title", nil), skip = missing("title"), side = "RIGHT" },

  { id = "cp-verdict", title = "The verdict",
    body = function() return GN .. "Craft it: +X each|r  profit on each one after the AH's cut.\n\n"
      .. YL .. "Craft it (yellow)|r  a profit, but smaller than what " .. G .. failN() .. " failed listings|r would cost you in deposits. "
      .. "Undercutting is fierce: a thin profit can vanish into relists.\n\n"
      .. RD .. "Buy it|r  buy it ready instead (for your own use)." end,
    rules = "- How many failed listings to cover is yours to set: Settings, " .. G .. "Crafting: failed listings to cover|r (default 5).",
    target = part("verdict", nil), skip = missing("verdict"), side = "RIGHT" },

  { id = "cp-time", title = "Craft time",
    body = "How long one takes to craft.\n\n"
      .. "When Kina has you crafting a part too (" .. CR .. "Craft|r beside a reagent), the line shows both times: "
      .. G .. "25s here, 49s with the Solid Blasting Powder you make|r. The grey line under it is the time and profit if you "
      .. G .. "buy|r that part instead.\n\n"
      .. "Short on time: buy the parts. Waiting for a boat: craft them.",
    rules = "- Kina times your own crafts and uses those times once it has two.",
    target = part("time", nil), skip = missing("time"), side = "RIGHT" },

  { id = "cp-duration", title = "How long to list",
    body = "Kina recommends " .. G .. "2h, 8h or 24h|r from how fast it sells, how often it's undercut, and the deposit for each.\n\n"
      .. G .. "2 hours|r for busy, fast-undercut items: the cheapest deposit, and you relist at the new price.\n"
      .. G .. "24 hours|r for slow, steady items: more time for the few buyers to find yours.",
    target = part("duration", nil), skip = missing("duration"), side = "RIGHT" },

  { id = "cp-record", title = "Your own record",
    body = "Once you've crafted and sold some, this line is " .. G .. "your real result|r: what your batches cost, what sold, "
      .. "the deposits you lost, and a verdict (" .. GN .. "keep|r, " .. YL .. "thin|r, " .. RD .. "stop|r).\n\n"
      .. G .. "Click it|r for Ledger > Crafts. Your own numbers beat any estimate.",
    rules = "- Kina reads your sales from the auction house mail: " .. G .. "open your mailbox|r after selling so it can count them.",
    target = part("record", nil), skip = missing("record"), side = "RIGHT" },

  { id = "cp-play", title = "The playbook: turning crafts into gold",
    body = "1. " .. G .. "Scan|r: open the auction house for a minute.\n"
      .. "2. " .. G .. "Find|r green tags in the list. Prefer steady (green) sell prices with plenty of sales a day.\n"
      .. "3. " .. G .. "Check|r the graph: is today's price normal, or a spike?\n"
      .. "4. " .. G .. "Cut costs|r: craft the parts marked " .. CR .. "Craft|r when the saving is worth the extra crafts.\n"
      .. "5. " .. G .. "Craft a small batch|r, list at Kina's price for the recommended time.\n"
      .. "6. " .. G .. "Collect your mail|r, then read your record. Keep what's green; stop what isn't.",
    rules = "- Watch the listed count: when it jumps (everyone crafting the same thing), keep batches small.\n"
      .. "- Raid and event demand fades: sell into it, don't stockpile.\n"
      .. "- Replay this tour any time with the " .. G .. "Kina Tour|r button.",
    side = "RIGHT" },
}

function CP.StartTour()
  if not (CP.parts and CP.parts.window and CP.parts.window:IsVisible()) then
    C.Print("open a profession window first, then press Kina Tour.")
    return
  end
  pcall(CP.Draw)
  T.Start(1, CP.TOUR, { name = "KINA TOUR · PROFESSIONS", skipText = "Close the tour" })
end

-- the button: top right, inside the window, left of its close button
local btn, btnFor
local function closeBtn(top)
  local best, br
  local tt = top.GetTop and top:GetTop()
  for _, c in ipairs({ top:GetChildren() }) do
    if c.IsShown and c:IsShown() and c.GetObjectType and c:GetObjectType() == "Button" and c ~= btn then
      local w, r, t = c:GetWidth() or 0, c:GetRight(), c:GetTop()
      if w > 0 and w <= 40 and r and t and tt and tt - t < 40 and (not br or r > br) then best, br = c, r end
    end
  end
  return best
end
function CP.TourButton(top)
  if not top then
    if btn then btn:Hide() end
    if T.active and T.list == CP.TOUR then T.Stop(true) end
    return
  end
  if not btn then
    btn = CreateFrame("Button", "KinaCraftTourButton", UIParent, "UIPanelButtonTemplate")
    btn.kinaCP = true
    btn:SetSize(84, 20)
    btn:SetText("Kina Tour")
    if C.Skin and C.Skin.Button then pcall(C.Skin.Button, btn) end
    btn:SetScript("OnClick", function() CP.StartTour() end)
    btn:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine("Kina Tour", 1, 0.77, 0.29)
      GameTooltip:AddLine("A walk through Kina's prices on this window, and how to turn them into gold.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  end
  if btnFor ~= top then
    btnFor = top
    btn:SetParent(top)
    btn:ClearAllPoints()
    local cb = closeBtn(top)
    if cb then btn:SetPoint("RIGHT", cb, "LEFT", -6, 0) else btn:SetPoint("TOPRIGHT", top, "TOPRIGHT", -40, -8) end
  end
  -- (above the window's own panels, as Kina's text is)
  btn:SetFrameStrata(top.GetFrameStrata and top:GetFrameStrata() or "MEDIUM")
  btn:SetFrameLevel(math.min(9000, ((top.GetFrameLevel and top:GetFrameLevel()) or 1) + 120))
  btn:Show()
end

-- 2.5.30: the switch at the top of the profession window: Kina's data on this window off and on
local tbtn, tbtnFor
function CP.ToggleButton(top)
  if not top then if tbtn then tbtn:Hide() end; return end
  if not tbtn then
    tbtn = CreateFrame("Button", "KinaCraftToggleButton", UIParent, "UIPanelButtonTemplate")
    tbtn.kinaCP = true
    tbtn:SetSize(76, 20)
    if C.Skin and C.Skin.Button then pcall(C.Skin.Button, tbtn) end
    tbtn:SetScript("OnClick", function()
      C.settings.cpHidden = not C.settings.cpHidden or nil
      if CP.Draw then pcall(CP.Draw) end
    end)
    tbtn:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine("Kina on this window", 1, 0.77, 0.29)
      GameTooltip:AddLine(C.settings.cpHidden and "Off: click to show Kina's prices here again." or "On: click to hide Kina's prices on this window.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    tbtn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  end
  tbtn:SetText(C.settings.cpHidden and "|cff9d9d9dKina: Off|r" or "|cff7cfc00Kina: On|r")
  if tbtnFor ~= top then
    tbtnFor = top
    tbtn:SetParent(top)
    tbtn:ClearAllPoints()
    local cb = closeBtn(top)
    -- left of the Tour button's spot (84 wide + gaps)
    if cb then tbtn:SetPoint("RIGHT", cb, "LEFT", -96, 0) else tbtn:SetPoint("TOPRIGHT", top, "TOPRIGHT", -130, -8) end
  end
  tbtn:SetFrameStrata(top.GetFrameStrata and top:GetFrameStrata() or "MEDIUM")
  tbtn:SetFrameLevel(math.min(9000, ((top.GetFrameLevel and top:GetFrameLevel()) or 1) + 120))
  tbtn:Show()
end
