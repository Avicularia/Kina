-- Kina 2.1.14: auto-sell (Taylor, Dec 4: "a toggle, off by default, that autosells anything
-- determined to have a better vendor price than anything else ... make sure it's not fighting
-- other addons [that sell junk] ... make sure it occurs after junk is sold so that the buyback
-- isn't buried").
--  * Kina never sells grey items: junk is left to your junk seller (or the game's own button).
--  * It waits for the junk to finish: until no sellable grey is left, or the grey count has
--    stopped falling for 3 seconds, and the bags have been quiet for a moment (15 s at most).
--    Then Kina sells, last, so its items sit on top of the merchant's Buyback.
--  * At most 12 a visit: the Buyback holds 12, so every one can be bought back.
--  * An item sells only when the vendor pays clearly more (15%) than its best other outlet
--    (your AH, Booty Bay's, disenchanting), Kina has an AH price for it (no price is not "worth
--    nothing"), and your AH prices are under a day old. Never: grey items, gear, quest items,
--    materials for recipes you know, tracked items, or anything you keep (/kina keep <item>).
--  * If the game refuses addon selling (WoW Forever blocks some addon actions not made by a click),
--    a "Sell N (Kina)" button appears on the merchant window: one click sells them.
local _, C = ...
local A = {}
C.AutoSell = A
A.EDGE = 1.15
A.MAX = 12
A.MIN_WAIT, A.MAX_WAIT, A.STALL, A.QUIET = 1.5, 15, 3, 1.2
A.SPACING = 0.35
A.FRESH_HOURS = 24

-- item classes auto-sell never touches: you use them, learn them or carry things in them
A.KEEP_CLASSES = { [0] = "consumable (food, potions, scrolls)", [1] = "bag", [5] = "reagent", [6] = "ammo",
  [9] = "recipe", [11] = "quiver", [13] = "key" }
function A.On() return C.settings and C.settings.autoSell == true end
local function keep() C.db.keep = type(C.db.keep) == "table" and C.db.keep or {}; return C.db.keep end
function A.Kept(id) return keep()[id] ~= nil end
function A.Keep(id, on) keep()[id] = on and true or nil end

local function info(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local i = C_Container.GetContainerItemInfo(bag, slot)
    if i then return i.itemID, i.stackCount, i.quality, i.hasNoValue, i.isLocked, i.isBound end
    return nil
  end
  if GetContainerItemInfo then
    local _, count, locked, quality, _, _, _, _, noValue, id = GetContainerItemInfo(bag, slot)
    return id, count, quality, noValue, locked
  end
end
local function slots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end
local function use(bag, slot)
  if C_Container and C_Container.UseContainerItem then return C_Container.UseContainerItem(bag, slot) end
  if UseContainerItem then return UseContainerItem(bag, slot) end
end

-- materials of recipes you know
local mats, matsKey
local function knownMats()
  local key = tostring(C.char and C.char.known and next(C.char.known))
  if mats and matsKey == key then return mats end
  mats, matsKey = {}, key
  for spell, r in pairs(C.RecipeCatalog and C.RecipeCatalog() or {}) do
    if C.IsKnown and C.IsKnown(spell) then for id in pairs(r.reagents or {}) do mats[id] = true end end
  end
  return mats
end

-- why an item sells (vendor each, best other) or nil and the reason it doesn't
-- 2.2.3 (Taylor: "kina must not sell any items automatically that are a material used in
-- quests. So keep it to selling only junk and actual gear items where vendor value is
-- greater than anything else"): only two kinds ever sell: grey junk (whatever is left after
-- your junk seller's turn) and unbound weapons and armor the vendor pays more for. Trade
-- goods, cloth, leather, herbs, quest items and everything else stay in your bags.
local function questNamed(id)
  local nm = GetItemInfo and GetItemInfo(id)
  if not nm then return false end
  local k = nm:lower()
  local store = C.db and type(C.db.questItems) == "table" and C.db.questItems
  return (store and store[k]) and true or false
end
A.QuestNamed = questNamed
function A.Verdict(id, bound)
  local r = C.Item and C.Item(id)
  if not r then return nil, "unknown item" end
  if r.cls == 12 then return nil, "quest item" end
  if questNamed(id) then return nil, "used in a quest" end
  if A.Kept(id) then return nil, "you keep it" end
  if r.q == 0 then
    -- junk: anything your junk seller left behind (it had its turn first)
    local vp = (C.VendorPrice and C.VendorPrice(id, true)) or 0
    if vp > 0 then return vp, 0 end
    return nil, "no vendor price"
  end
  if not C.IsGear(r) then return nil, "not junk or gear" end
  if bound then return nil, "soulbound gear (yours to wear)" end
  -- 2.2.1 (QA, Dec 4): things you carry to use. The dry run on Taylor's real bags sold food and a
  -- healing potion because the vendor paid 6c against the AH's 5c.
  if A.KEEP_CLASSES[r.cls] then return nil, A.KEEP_CLASSES[r.cls] end
  if A.Kept(id) then return nil, "you keep it" end
  if C.IsTracked and C.IsTracked(id) then return nil, "tracked" end
  if knownMats()[id] then return nil, "a material for your recipes" end
  local T = C.Transport
  local x = T and T.Item and T.Item(id)
  if not (x and x.vendor and x.vendor > 0) then return nil, "no vendor price" end
  if not (x.homeLow or x.bbLow) then return nil, "no AH price yet" end
  local age = C.ScanAgeMinutes and C.ScanAgeMinutes()
  -- (2.2.1: a scan time in the future, from a wrong clock, isn't "fresh")
  if not age or age < -60 or age > A.FRESH_HOURS * 60 then return nil, "AH prices too old" end
  local other = math.max(x.homeNet or 0, x.bbNet or 0, x.de or 0)
  if x.vendor < other * A.EDGE then return nil, "sells better elsewhere" end
  return x.vendor, other
end

-- what would sell now: { {bag, slot, id, count, each}, ... } (most valuable first, 12 at most,
-- or `max`); the second value says how many qualify in all
function A.List(max)
  local out = {}
  for _, bag in ipairs(C.PlayerBags()) do
    for slot = 1, slots(bag) do
      local id, count, _, noValue, locked, bound = info(bag, slot)
      if id and not noValue and not locked then
        local each = A.Verdict(id, bound)
        if each then out[#out + 1] = { bag = bag, slot = slot, id = id, count = count or 1, each = each } end
      end
    end
  end
  table.sort(out, function(a, b) return a.each * a.count > b.each * b.count end)
  local total = #out
  for i = #out, (max or A.MAX) + 1, -1 do out[i] = nil end
  return out, total
end

local function greys()
  local n = 0
  for _, bag in ipairs(C.PlayerBags()) do
    for slot = 1, slots(bag) do
      local id, _, q, noValue = info(bag, slot)
      if id and q == 0 and not noValue then n = n + 1 end
    end
  end
  return n
end

------------------------------------------------------------------ at the merchant
local open, run, lastBag, button = false, 0, 0, nil
local sold, soldValue, soldLinks = 0, 0, {}

local function report()
  if sold > 0 then
    C.Print(string.format("sold %d item%s at the vendor for %s: %s  (Buyback has them; /kina keep <item> to stop one)",
      sold, sold == 1 and "" or "s", C.Money(soldValue), table.concat(soldLinks, " ")))
  end
  sold, soldValue, soldLinks = 0, 0, {}
end

local function showButton(list)
  if not (MerchantFrame and CreateFrame) then return end
  if not button then
    button = CreateFrame("Button", "KinaSellButton", MerchantFrame, "UIPanelButtonTemplate")
    button:SetSize(130, 22)
    button:SetPoint("TOPRIGHT", MerchantFrame, "TOPRIGHT", -40, -44)
    button:SetScript("OnClick", function() A.SellNow(true) end)
    button:SetScript("OnEnter", function(s)
      if not GameTooltip then return end
      C.TipOwner(s)
      GameTooltip:AddLine("Kina: sells the items the vendor pays clearly more for than the AH or disenchanting.", 1, 1, 1, true)
      for _, x in ipairs(A.List()) do GameTooltip:AddLine(string.format("%dx %s  %s", x.count, (C.Item(x.id) or {}).name or x.id, C.Money(x.each * x.count)), 0.8, 0.8, 0.8) end
      GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  end
  button:SetText(string.format("Sell %d (Kina)", #list))
  button:SetShown(#list > 0)
end

-- 2.1.14 (Taylor: "When it sells 12, immediately pop up a button that says "sell all" and another
-- one that says "sell another 12""): more qualify than the 12 the Buyback holds
local moreAll, moreNext
local function hideMore() if moreAll then moreAll:Hide(); moreNext:Hide() end end
local function showMore(left)
  if not (MerchantFrame and CreateFrame) then return end
  if not moreAll then
    moreAll = CreateFrame("Button", "KinaSellAllButton", MerchantFrame, "UIPanelButtonTemplate")
    moreAll:SetSize(110, 22); moreAll:SetPoint("TOPRIGHT", MerchantFrame, "TOPRIGHT", -40, -44)
    moreAll:SetText("Sell all")
    moreAll:SetScript("OnClick", function() hideMore(); A.SellNow(true, 1000) end)
    moreNext = CreateFrame("Button", "KinaSellMoreButton", MerchantFrame, "UIPanelButtonTemplate")
    moreNext:SetSize(140, 22); moreNext:SetPoint("RIGHT", moreAll, "LEFT", -6, 0)
    moreNext:SetText("Sell another 12")
    moreNext:SetScript("OnClick", function() hideMore(); A.SellNow(true, A.MAX) end)
    for _, b in ipairs({ moreAll, moreNext }) do
      b:SetScript("OnEnter", function(s)
        if not GameTooltip then return end
        C.TipOwner(s)
        local _, n = A.List(1000)
        GameTooltip:AddLine(string.format("Kina: %d more the vendor pays best for. The Buyback only keeps the last 12 sold.", n), 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
  end
  moreAll:SetText(string.format("Sell all (%d)", left))
  moreAll:Show(); moreNext:SetShown(left > A.MAX)
end
function A.More() local _, n = A.List(1000); return n end

-- sell the list: one at a time from a timer (auto), or all at once from your click
function A.SellNow(byClick, max)
  local list = A.List(max)
  if #list == 0 then if button then button:Hide() end; report(); return 0 end
  local myRun = run
  -- what really sold: the bag counts afterwards (a refused sell raises no error)
  local before, tried = {}, {}
  local function count(id) return GetItemCount and GetItemCount(id) or 0 end
  local function one(x)
    local id = info(x.bag, x.slot)
    if id ~= x.id then -- the bag changed: find it again
      local found
      for _, bag in ipairs(C.PlayerBags()) do
        for slot = 1, slots(bag) do
          local sid, _, _, _, locked = info(bag, slot)
          if sid == x.id and not locked then found = true; x.bag, x.slot = bag, slot; break end
        end
        if found then break end
      end
      if not found then return false end
    end
    if before[x.id] == nil then before[x.id] = count(x.id) end
    x.link = (C_Container and C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(x.bag, x.slot))
      or (GetContainerItemLink and GetContainerItemLink(x.bag, x.slot))
    tried[#tried + 1] = x
    return pcall(use, x.bag, x.slot)
  end
  local function settle()
    local gone = {}
    for id, n in pairs(before) do gone[id] = n - count(id) end
    for _, x in ipairs(tried) do
      if (gone[x.id] or 0) >= x.count then
        gone[x.id] = gone[x.id] - x.count
        sold = sold + 1; soldValue = soldValue + x.each * x.count; soldLinks[#soldLinks + 1] = x.link or ("item " .. x.id)
      end
    end
    return sold
  end
  if byClick then
    for _, x in ipairs(list) do one(x) end
    C.After(1.5, function()
      if not open then return end
      settle(); report()
      local n = A.More()
      if A.blocked then showButton(A.List()) end
      if n > 0 and not A.blocked then showMore(n) end
    end)
    return #list
  end
  local i = 0
  local function step()
    if not open or run ~= myRun then return end
    i = i + 1
    local x = list[i]
    if not x then
      -- check it worked: still there after the sells means the game blocks addon selling
      C.After(1.5, function()
        if not open or run ~= myRun then return end
        if settle() == 0 and #tried > 0 then A.blocked = true; showButton(A.List())
        else
          report()
          local n = A.More()
          if n > 0 then showMore(n) end  -- 12 sold and more left: Sell all / Sell another 12
        end
      end)
      return
    end
    one(x)
    C.After(A.SPACING, step)
  end
  step()
  return #list
end

-- wait for the junk sellers, then sell
local function begin()
  run = run + 1
  local myRun, t0 = run, GetTime and GetTime() or 0
  local last, lastChange = greys(), t0
  local function tick()
    if not open or run ~= myRun then return end
    local now = GetTime and GetTime() or 0
    local g = greys()
    if g ~= last then last, lastChange = g, now end
    local junkDone = g == 0 or now - lastChange >= A.STALL
    local quiet = now - lastBag >= A.QUIET
    if (now - t0 >= A.MIN_WAIT and junkDone and quiet) or now - t0 >= A.MAX_WAIT then
      if A.blocked then showButton(A.List()) else A.SellNow(false) end
      return
    end
    C.After(0.25, tick)
  end
  C.After(0.25, tick)
end

C.On("MERCHANT_SHOW", function()
  open = true
  if not A.On() then return end
  begin()
end)
C.On("MERCHANT_CLOSED", function()
  open = false; run = run + 1
  if button then button:Hide() end
  hideMore()
  report()
end)
C.On("BAG_UPDATE", function() lastBag = GetTime and GetTime() or 0 end)
C.On("BAG_UPDATE_DELAYED", function() lastBag = GetTime and GetTime() or 0 end)
