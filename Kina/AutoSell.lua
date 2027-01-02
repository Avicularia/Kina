-- Kina



















local _, C = ...
local GetItemInfo, GetItemCount = C.GetItemInfo, C.GetItemCount
local A = {}
C.AutoSell = A
A.EDGE = 1.15
A.MAX = 12
A.MIN_WAIT, A.MAX_WAIT, A.STALL, A.QUIET = 1.5, 15, 3, 1.2
A.SPACING = 0.35
A.FRESH_HOURS = 24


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

function A.EnchantOf(bag, slot)
  local link
  if C_Container and C_Container.GetContainerItemLink then link = C_Container.GetContainerItemLink(bag, slot)
  elseif GetContainerItemLink then link = GetContainerItemLink(bag, slot) end
  if type(link) ~= "string" then return nil end
  local ench = link:match("|Hitem:%-?%d+:(%-?%d*)")
  if not ench then return nil end
  return tonumber(ench) or 0
end
local function slots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end
local function use(bag, slot)
  if C_Container and C_Container.UseContainerItem then return C_Container.UseContainerItem(bag, slot) end
  if UseContainerItem then return UseContainerItem(bag, slot) end
end


local mats, outs, matsKey
local function knownMats()
  local key = tostring(C.char and C.char.known and next(C.char.known))
  if mats and matsKey == key then return mats, outs end
  mats, outs, matsKey = {}, {}, key
  for spell, r in pairs(C.RecipeCatalog and C.RecipeCatalog() or {}) do
    if C.IsKnown and C.IsKnown(spell) then
      for id in pairs(r.reagents or {}) do mats[id] = true end
      if r.out then outs[r.out] = true end
    end
  end
  return mats, outs
end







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

    local vp = (C.VendorPrice and C.VendorPrice(id, true)) or 0
    if vp > 0 then return vp, 0 end
    return nil, "no vendor price"
  end
  if not C.IsGear(r) then return nil, "not junk or gear" end
  if bound then return nil, "soulbound gear (yours to wear)" end


  if A.KEEP_CLASSES[r.cls] then return nil, A.KEEP_CLASSES[r.cls] end
  if A.Kept(id) then return nil, "you keep it" end
  if C.IsTracked and C.IsTracked(id) then return nil, "tracked" end
  local km, ko = knownMats()
  if km[id] then return nil, "a material for your recipes" end

  local okb, crafted = pcall(function() return C.Batches and C.Batches.For and #(C.Batches.For(id)) > 0 end)
  if ko[id] or (okb and crafted) then return nil, "something you craft" end
  local T = C.Transport
  local x = T and T.Item and T.Item(id)
  if not (x and x.vendor and x.vendor > 0) then return nil, "no vendor price" end
  if not (x.homeLow or x.bbLow) then return nil, "no AH price yet" end
  local age = C.ScanAgeMinutes and C.ScanAgeMinutes()

  if not age or age < -60 or age > A.FRESH_HOURS * 60 then return nil, "AH prices too old" end
  local other = math.max(x.homeNet or 0, x.bbNet or 0, x.de or 0)
  if x.vendor < other * A.EDGE then return nil, "sells better elsewhere" end
  return x.vendor, other
end



function A.List(max)
  local out = {}
  for _, bag in ipairs(C.PlayerBags()) do
    for slot = 1, slots(bag) do
      local id, count, _, noValue, locked, bound = info(bag, slot)
      if id and not noValue and not locked then
        local each = A.Verdict(id, bound)

        if each and A.EnchantOf(bag, slot) ~= 0 then each = nil end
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


function A.SellNow(byClick, max)
  local list = A.List(max)
  if #list == 0 then if button then button:Hide() end; report(); return 0 end
  local myRun = run

  local before, tried = {}, {}
  local function count(id) return GetItemCount and GetItemCount(id) or 0 end
  local function one(x)
    local id = info(x.bag, x.slot)
    if id ~= x.id then
      local found
      for _, bag in ipairs(C.PlayerBags()) do
        for slot = 1, slots(bag) do
          local sid, _, _, _, locked = info(bag, slot)
          if sid == x.id and not locked and A.EnchantOf(bag, slot) == 0 then found = true; x.bag, x.slot = bag, slot; break end
        end
        if found then break end
      end
      if not found then return false end
    end
    if A.EnchantOf(x.bag, x.slot) ~= 0 then return false end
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

      C.After(1.5, function()
        if not open or run ~= myRun then return end
        if settle() == 0 and #tried > 0 then A.blocked = true; showButton(A.List())
        else
          report()
          local n = A.More()
          if n > 0 then showMore(n) end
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
