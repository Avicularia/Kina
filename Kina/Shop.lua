-- Kina






local _, C = ...
local GetItemInfo, GetItemInfoInstant, GetItemCount, GetItemIcon = C.GetItemInfo, C.GetItemInfoInstant, C.GetItemCount, C.GetItemIcon
local S = {}
C.Shop = S



local W = 488
local ROW_H = 20
local MAX_ROWS, MAX_SUG = 12, 5
local QUOTE_LIFE = 30
local GOLD, GREY, AMBER, GREEN, RED, WHITE = "|cffffc857", "|cff9d9d9d", "|cffffb84a", "|cff7cfc00", "|cffff6060", "|cffffffff"
local TEAL, STOCKED = "|cff6fd6c8", "|cff4fe3a1"


local SUGGEST_CLASS = { [0] = true, [5] = true, [6] = true }

local function AH() return C_AuctionHouse end
local function now() return (GetTime and GetTime()) or 0 end

local function ahFrame() if C.AHWindow then return C.AHWindow() end end


local function craftFrame()
  local CP = C.CraftPrices
  if not (CP and CP.Frame) then return nil end
  local ok, w = pcall(CP.Frame)
  if ok and w and w.IsVisible and w:IsVisible() then return w end
end
local function host()
  local a = C.ahOpen and ahFrame()
  if a then return a, "ah" end
  local w = craftFrame()
  if w then return w, "craft" end
end
S.Host = host


function S.Data()
  local ch = C.char
  if type(ch) ~= "table" then return { items = {}, skip = {} } end
  local d = ch.shop
  if type(d) ~= "table" then d = {}; ch.shop = d end
  if type(d.items) ~= "table" then d.items = {} end
  if type(d.skip) ~= "table" then d.skip = {} end
  return d
end
local function find(id)
  for i, e in ipairs(S.Data().items) do if e.id == id then return e, i end end
end
function S.Has(id) return find(tonumber(id)) ~= nil end
function S.Count() return #S.Data().items end
function S.Have(id) return (GetItemCount and GetItemCount(id, true)) or 0 end



local function mailBook()
  local d = S.Data()
  if type(d.mail) ~= "table" then d.mail = {} end
  return d.mail
end
function S.ScanBuys()
  local d = S.Data()
  local nowT = C.Now and C.Now() or 0
  if not d.buySeen then d.buySeen = nowT; return end
  local list = C.Trades and C.Trades() or {}
  local book = mailBook()
  for i = #list, math.max(1, #list - 300), -1 do
    local x = list[i]
    local t = tonumber(x.t) or 0
    if t < d.buySeen - 5 then break end
    if x.kind == "ahbuy" and not x.shopSeen and x.id and (find(x.id) or (C.CraftPlan and C.CraftPlan.Uses(x.id))) and (tonumber(x.qty) or 0) > 0 then
      x.shopSeen = true


      local dup = false
      if x.late then
        for j = i - 1, math.max(1, i - 60), -1 do
          local y = list[j]
          if y.kind == "ahbuy" and y.id == x.id and not y.late and tonumber(y.qty) == tonumber(x.qty) and t - (tonumber(y.t) or 0) <= 3600 then dup = true; break end
        end
      end
      if not dup then
        local m = book[x.id] or { n = 0, arr = 0, last = S.Have(x.id) }
        m.n = m.n + x.qty; m.t = t
        book[x.id] = m
      end
    end
  end
  d.buySeen = nowT
end
function S.InMail(id)
  local book = mailBook()
  local m = book[id]
  if not m then return 0 end
  local have = S.Have(id)


  if m.last == nil then m.last = m.have0 or have; m.arr = math.max(0, have - (m.have0 or have)); m.have0 = nil end
  if have > m.last then m.arr = (m.arr or 0) + (have - m.last) end
  m.last = have
  local left = m.n - (m.arr or 0)
  if left <= 0 or ((C.Now and C.Now() or 0) - (m.t or 0)) > 30 * 86400 then book[id] = nil; return 0 end
  return left
end

function S.ReadInbox()
  if not (GetInboxNumItems and GetInboxItem) then return end
  local shown, total = GetInboxNumItems()
  shown = tonumber(shown) or 0
  local all = (tonumber(total) or shown) <= shown
  local real = {}
  for i = 1, shown do
    for j = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
      local ok, _, iid, _, cnt = pcall(GetInboxItem, i, j)
      iid = ok and tonumber(iid)
      if iid then real[iid] = (real[iid] or 0) + (tonumber(cnt) or 1) end
    end
  end
  local book, nowT = mailBook(), C.Now and C.Now() or 0
  local function tracked(id) return find(id) or (C.CraftPlan and C.CraftPlan.Uses and C.CraftPlan.Uses(id)) end
  for id in pairs(book) do if not real[id] and all then book[id] = nil end end
  for id, n in pairs(real) do
    if book[id] or tracked(id) then book[id] = { n = n, arr = 0, last = S.Have(id), t = nowT } end
  end
end
C.On("MAIL_INBOX_UPDATE", function() if pcall(S.ReadInbox) and S.Refresh then S.Refresh() end end)
function S.Need(id)
  local e = find(id)
  if not e then return 0 end
  return math.max(0, (e.want or 0) - S.Have(id) - S.InMail(id))
end
function S.WantOf(id) local e = find(id); return e and e.want or 0 end
local function maxStack(id)
  if not GetItemInfo then return 1 end
  local st = select(8, GetItemInfo(id))
  return tonumber(st) or 1
end
local function nameOf(id)
  local n = GetItemInfo and GetItemInfo(id)
  if not n and C.Item then local r = C.Item(id); n = r and r.name end
  return n or ("item " .. tostring(id))
end
S.NameOf = nameOf
local function iconOf(id)
  if GetItemIcon then local t = GetItemIcon(id); if t then return t end end
  if GetItemInfoInstant then local t = select(5, GetItemInfoInstant(id)); if t then return t end end
  return 134400
end
S.IconOf = iconOf

local function priceOf(id)
  local mi = C.MarketItem and C.MarketItem(id)
  local p = mi and (mi.m or mi.d)
  return (p and p > 0) and p or nil
end

function S.Add(id, want)
  id = tonumber(id)
  if not id then return false end
  local e = find(id)
  if e then
    if want then e.want = math.max(0, math.floor(want)) end
    S.Refresh()
    return false, "already"
  end
  if not want then local st = maxStack(id); want = st > 1 and math.min(20, st) or 1 end
  local d = S.Data()
  d.items[#d.items + 1] = { id = id, want = math.max(1, math.floor(want)) }
  d.skip[id] = nil
  S.Refresh()
  return true
end
function S.Remove(id)
  local _, i = find(id)
  if i then table.remove(S.Data().items, i) end
  if S.buy and S.buy.id == id then S.ClearBuy(true) end
  S.Refresh()
end
function S.SetWant(id, n)
  local e = find(id)
  n = tonumber(n)
  if e and n and n >= 0 then e.want = math.floor(n) end
  S.Refresh()
end
function S.Skip(id) S.Data().skip[id] = true; S.Refresh() end


function S.Rows()
  local todo, done = {}, {}
  pcall(S.ScanBuys)
  for _, e in ipairs(S.Data().items) do
    local have, mail = S.Have(e.id), S.InMail(e.id)
    local r = { id = e.id, want = e.want or 0, have = have, mail = mail, need = math.max(0, (e.want or 0) - have - mail), price = priceOf(e.id) }
    if r.need > 0 then todo[#todo + 1] = r else done[#done + 1] = r end
  end
  for _, r in ipairs(done) do todo[#todo + 1] = r end
  return todo
end



function S.Suggestions()
  local d, seen, out = S.Data(), {}, {}
  local CT = C_Container
  if not (CT and CT.GetContainerNumSlots and CT.GetContainerItemInfo and C.PlayerBags) then return out end
  for _, bag in ipairs(C.PlayerBags()) do
    for slot = 1, CT.GetContainerNumSlots(bag) or 0 do
      local info = CT.GetContainerItemInfo(bag, slot)
      local id = info and info.itemID
      if id and not seen[id] then
        seen[id] = true
        if not info.isBound and not d.skip[id] and not find(id) and priceOf(id) then
          local classID = GetItemInfoInstant and select(6, GetItemInfoInstant(id))
          local nm = nameOf(id)
          if SUGGEST_CLASS[classID] and not nm:find("^Conjured") then
            out[#out + 1] = { id = id, have = S.Have(id), name = nm }
          end
        end
      end
    end
  end
  table.sort(out, function(x, y) return x.name < y.name end)
  return out
end


local function keyOf(id)
  local A = AH()
  if A and A.MakeItemKey then local ok, k = pcall(A.MakeItemKey, id); if ok and k then return k end end
  return { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end
local function isCommodity(id)
  local A = AH()
  if A and A.GetItemKeyInfo then
    local ok, info = pcall(A.GetItemKeyInfo, keyOf(id))
    if ok and type(info) == "table" then return info.isCommodity and true or false end
  end
  return maxStack(id) > 1
end

S.KeyOf, S.IsCommodity = keyOf, isCommodity


local pendingFill
local function fill(id)
  local p = pendingFill
  if not (p and p.id == id) then return end
  pendingFill = nil
  local a = ahFrame()
  local ev = AuctionHouseFrameMixin and AuctionHouseFrameMixin.Event and AuctionHouseFrameMixin.Event.CommoditiesQuantitySelectionChanged
  if a and ev and a.TriggerEvent then pcall(a.TriggerEvent, a, ev, p.n) end
end
S.Fill = fill
function S.Find(id)
  local a, own = ahFrame()
  if not (C.ahOpen and a and own) then
    if C.Prices and C.Prices.Open then C.Prices.Open(nameOf(id)) end
    return
  end
  local A = AH()
  local key = keyOf(id)
  local info
  if A and A.GetItemKeyInfo then local ok, i = pcall(A.GetItemKeyInfo, key); if ok then info = i end end
  if type(info) == "table" and a.SelectBrowseResult then
    local ok = pcall(a.SelectBrowseResult, a, { itemKey = key, minPrice = priceOf(id) or 0, totalQuantity = 0 })
    if ok then
      local need = S.Need(id)
      if info.isCommodity and need > 0 then
        pendingFill = { id = id, n = need }
        C.After(2.5, function() fill(id) end)
      end
      return
    end
  end

  if a.SetDisplayMode and AuctionHouseFrameDisplayMode then pcall(a.SetDisplayMode, a, AuctionHouseFrameDisplayMode.Buy) end
  if a.SetSearchText then pcall(a.SetSearchText, a, nameOf(id)) end
  if a.SearchBar and a.SearchBar.StartSearch then pcall(a.SearchBar.StartSearch, a.SearchBar) end
end
C.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, id)
  if pendingFill and pendingFill.id == id then C.After(0.15, function() fill(id) end) end
end)
C.On("COMMODITY_SEARCH_RESULTS_RECEIVED", function()
  local p = pendingFill
  if p then C.After(0.15, function() fill(p.id) end) end
end)




S.buy = nil
function S.ClearBuy(cancel)
  local b = S.buy
  S.buy = nil
  local A = AH()
  if cancel and b and b.commodity and b.stage == "quoted" and A and A.CancelCommoditiesPurchase then pcall(A.CancelCommoditiesPurchase) end
  if S.Draw then S.Draw() end
end
local function bought(b)
  C.Print(string.format("shopping list: bought %d %s for %s.", b.qty or 0, nameOf(b.id), C.Money(b.total or 0)))
  if b.plan then C.CraftPlan.Spent(b.id) end
  S.ClearBuy()
  C.After(0.6, S.Refresh); C.After(2.5, S.Refresh)
end

function S.Jumped(b)
  local known = b and priceOf(b.id)
  return (b and b.unit and known and b.unit > known * 1.5 + 100) and true or false
end
function S.Buy(id)
  if S.Need(id) <= 0 and not (S.buy and S.buy.id == id) then return end
  if not C.ahOpen then C.Print("shopping list: open the auction house to buy."); return end
  local A = AH()
  if not A then return end
  local b = S.buy
  if b and b.id == id and b.stage == "quoted" then
    if now() - b.at > QUOTE_LIFE then
      S.ClearBuy(true); C.Print("shopping list: that price is too old now. Click Buy again."); return
    end
    local fn = b.commodity and A.ConfirmCommoditiesPurchase or A.PlaceBid
    if not fn then return end
    b.stage, b.at = "buying", now()
    local ok
    if b.commodity then ok = pcall(fn, id, b.qty) else ok = pcall(fn, b.auctionID, b.buyout) end
    if not ok then S.ClearBuy(); C.Print("shopping list: the auction house refused that purchase.") end
    S.Draw()
    return
  end
  if b and b.stage == "buying" and now() - b.at < 6 then return end
  if b then S.ClearBuy(true) end
  local need = S.Need(id)
  if need <= 0 then return end
  local com = isCommodity(id)
  S.buy = { id = id, qty = need, stage = "asking", at = now(), commodity = com }
  local ok
  if com then
    ok = A.StartCommoditiesPurchase and pcall(A.StartCommoditiesPurchase, id, need)
  else
    local sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } }
    ok = A.SendSearchQuery and pcall(A.SendSearchQuery, keyOf(id), sorts, true)
  end
  if not ok then S.buy = nil; C.Print("shopping list: the auction house didn't answer. Try again in a moment.") end
  S.Draw()
end
C.On("COMMODITY_PRICE_UPDATED", function(_, unit, total)
  local b = S.buy
  if not (b and b.commodity and b.stage == "asking" and now() - b.at < 10) then return end
  b.stage, b.at, b.unit, b.total = "quoted", now(), tonumber(unit), tonumber(total)
  if C.CraftPlan and C.CraftPlan.TooDear(b) then
    C.CraftPlan.Spent(b.id); S.ClearBuy(true); C.CraftPlan.Look(b.id)
    C.Print("shopping list: the cheap " .. nameOf(b.id) .. " just changed, so nothing was bought. Kina is looking again.")
    return
  end
  S.Draw()
end)
C.On("COMMODITY_PRICE_UNAVAILABLE", function()
  local b = S.buy
  if b and b.commodity and b.stage == "asking" then
    S.ClearBuy(); C.Print("shopping list: not enough " .. nameOf(b.id) .. " for sale right now.")
    if b.plan then C.CraftPlan.Spent(b.id) end
  end
end)
C.On("COMMODITY_PURCHASE_SUCCEEDED", function()
  local b = S.buy
  if b and b.commodity and b.stage == "buying" then bought(b) end
end)
C.On("COMMODITY_PURCHASE_FAILED", function()
  local b = S.buy
  if b and b.commodity and b.stage == "buying" then
    S.ClearBuy(); C.Print("shopping list: that purchase didn't go through (the price may have moved). Click Buy again.")
  end
end)
C.On("ITEM_SEARCH_RESULTS_UPDATED", function(_, key)
  local b = S.buy
  local id = type(key) == "table" and key.itemID
  if not (b and not b.commodity and b.stage == "asking" and id == b.id) then return end
  local A = AH()
  if not (A and A.GetNumItemSearchResults and A.GetItemSearchResultInfo) then return end
  local fit, any
  for i = 1, A.GetNumItemSearchResults(key) or 0 do
    local r = A.GetItemSearchResultInfo(key, i)
    if r and r.auctionID and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem then
      local q = math.max(1, r.quantity or 1)
      local u = r.buyoutAmount / q
      if q <= b.qty and (not fit or u < fit.u) then fit = { r = r, u = u, q = q } end
      if not any or u < any.u then any = { r = r, u = u, q = q } end
    end
  end
  local pick = fit or any
  if not pick then S.ClearBuy(); C.Print("shopping list: no " .. nameOf(b.id) .. " for sale right now."); return end
  b.stage, b.at = "quoted", now()
  b.auctionID, b.buyout, b.qty = pick.r.auctionID, pick.r.buyoutAmount, pick.q
  b.unit, b.total = math.floor(pick.u + 0.5), pick.r.buyoutAmount
  S.Draw()
end)
C.On("AUCTION_HOUSE_PURCHASE_COMPLETED", function()
  local b = S.buy
  if b and not b.commodity and b.stage == "buying" then bought(b) end
end)


local f
local function btn(parent, text, w, h, fn)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h or 20); b:SetText(text)
  if C.Skin and C.Skin.Button then C.Skin.Button(b) end
  b:SetScript("OnClick", fn)
  return b
end


local function stockedLook(b, on)
  if on and not b.stockFace then
    local f = CreateFrame("Frame", nil, b)
    f:SetAllPoints(b); f:SetFrameLevel((b:GetFrameLevel() or 1) + 3)
    if f.EnableMouse then f:EnableMouse(false) end
    local fill = f:CreateTexture(nil, "BACKGROUND"); fill:SetPoint("TOPLEFT", 1, -1); fill:SetPoint("BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.06, 0.20, 0.14, 1)
    if fill.SetGradient and CreateColor then pcall(fill.SetGradient, fill, "VERTICAL", CreateColor(0.04, 0.14, 0.10, 1), CreateColor(0.08, 0.25, 0.18, 1)) end
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local t = f:CreateTexture(nil, "BORDER"); t:SetColorTexture(0.25, 0.75, 0.53, 1)
      t:SetPoint(e[1]); t:SetPoint(e[2]); if e[3] then t:SetHeight(1) else t:SetWidth(1) end
    end
    local hi = f:CreateTexture(nil, "BORDER", nil, 1); hi:SetPoint("TOPLEFT", 2, -2); hi:SetPoint("TOPRIGHT", -2, -2); hi:SetHeight(1)
    hi:SetColorTexture(0.63, 1, 0.82, 0.25)
    local fs = C.Text(f, "OVERLAY", "GameFontHighlightSmall"); fs:SetPoint("CENTER", 0, 0)
    local bt = b.GetFontString and b:GetFontString()


    local fnt, sz, fl
    if bt then fnt, sz, fl = bt:GetFont() end
    if fnt and sz then fs:SetFont(fnt, sz, fl or "") end
    fs:SetText("Stocked"); fs:SetTextColor(0.44, 0.94, 0.71)
    b.stockFace = f
  end
  if b.stockFace then b.stockFace:SetShown(on and true or false) end
end
local function edit(parent, w)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 18); e:SetAutoFocus(false)
  if e.SetNumeric then e:SetNumeric(true) end
  if e.SetMaxLetters then e:SetMaxLetters(6) end
  if e.SetJustifyH then e:SetJustifyH("CENTER") end
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  return e
end
local function text(parent, font)
  local t = C.Text(parent, "OVERLAY", font or "GameFontHighlightSmall")
  if t.SetWordWrap then t:SetWordWrap(false) end
  return t
end
local function tip(owner, lines)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  for i, l in ipairs(lines) do
    if i == 1 then GameTooltip:AddLine(l, 1, 0.82, 0.29) else GameTooltip:AddLine(l, 1, 1, 1, true) end
  end
  GameTooltip:Show()
end
local function hideTip() if GameTooltip then GameTooltip:Hide() end end
local function hook(b, ev, fn) if b.HookScript then b:HookScript(ev, fn) else b:SetScript(ev, fn) end end

S.UI = { btn = btn, edit = edit, text = text, tip = tip, hideTip = hideTip, hook = hook, stockedLook = stockedLook }
local function makeRow(i, sug)
  local r = CreateFrame("Button", nil, f)
  r:SetSize(W - 28, ROW_H)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.035 or 0)
  r.hl = r:CreateTexture(nil, "BORDER"); r.hl:SetAllPoints(); r.hl:SetColorTexture(0.86, 0.6, 0.2, 0.2); r.hl:Hide()
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 2, 0)
  r.name = text(r); r.name:SetPoint("LEFT", 25, 0); r.name:SetWidth(146); r.name:SetJustifyH("LEFT")
  r.have = text(r); r.have:SetPoint("RIGHT", r, "LEFT", 238, 0); r.have:SetWidth(66); r.have:SetJustifyH("RIGHT")
  r.want = edit(r, 60); r.want:SetPoint("LEFT", 248, 0)
  r.buyN = text(r); r.buyN:SetPoint("RIGHT", r, "LEFT", 380, 0); r.buyN:SetWidth(68); r.buyN:SetJustifyH("RIGHT")
  r.act = btn(r, sug and "+ Add" or "Buy", 56, 18)
  r.act:SetPoint("LEFT", 385, 0)
  r.del = CreateFrame("Button", nil, r); r.del:SetSize(18, 18); r.del:SetPoint("LEFT", 442, 0)
  r.del.t = text(r.del, "GameFontNormal"); r.del.t:SetPoint("CENTER"); r.del.t:SetText(sug and (GREY .. "x|r") or "|cffc0503ax|r")
  local dhl = r.del:CreateTexture(nil, "HIGHLIGHT"); dhl:SetAllPoints(); dhl:SetColorTexture(1, 1, 1, 0.12)

  r:SetScript("OnEnter", function(self)
    self.hl:Show()
    if self.id and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id)
      if not sug then
        local _, own = ahFrame()
        GameTooltip:AddLine(C.ahOpen and own and "Click: search it at the auction house" or "Click: look it up in Kina prices", 0.6, 0.6, 0.6)
      end
      GameTooltip:Show()
    end
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); hideTip() end)
  r:SetScript("OnClick", function(self)
    if not self.id then return end
    if IsShiftKeyDown and IsShiftKeyDown() then
      local link = C.ItemLink and C.ItemLink(self.id)
      if link then C.LinkToChat(link) end
      return
    end
    if not sug then S.Find(self.id) end
  end)
  if sug then
    r.act:SetScript("OnClick", function()
      if not r.id then return end
      local n = tonumber(r.want:GetText() or "") or r.haveN or 1
      S.Add(r.id, math.max(1, n))
    end)
    hook(r.act, "OnEnter", function(self) tip(self, { "Add to your list", "Adds it with the number in the box as how many you want to carry." }) end)
    hook(r.act, "OnLeave", hideTip)
    r.want:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if r.id then S.Add(r.id, math.max(1, tonumber(self:GetText() or "") or 1)) end end)
    r.del:SetScript("OnClick", function() if r.id then S.Skip(r.id) end end)
    r.del:SetScript("OnEnter", function(self) tip(self, { "Stop suggesting this" }) end)
  else
    r.act:SetScript("OnClick", function() if r.id and not r.stocked then S.Buy(r.id) end end)
    hook(r.act, "OnEnter", function(self)
      local b = S.buy
      if r.stocked and r.id then
        local mail = S.InMail(r.id)
        tip(self, { "Stocked", "You have " .. S.Have(r.id) .. (mail > 0 and (", and " .. mail .. " more waiting in your mailbox") or "") .. ". Nothing to buy." })
      elseif not C.ahOpen then tip(self, { "Buy", "Open the auction house to buy." })
      elseif b and b.id == r.id and b.stage == "quoted" then
        local l = { "Confirm", string.format("Buy %d for %s (%s each).", b.qty or 0, C.Money(b.total or 0), C.Money(b.unit or 0)) }
        if S.Jumped(b) then l[#l + 1] = RED .. "That's well above today's scan price.|r" end
        tip(self, l)
      else tip(self, { "Buy", "Asks the auction house what the number to buy costs right now. Then click Confirm to buy at that price." }) end
    end)
    hook(r.act, "OnLeave", hideTip)
    local function setWant(self) if r.id then S.SetWant(r.id, tonumber(self:GetText() or "")) end end
    r.want:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    r.want:SetScript("OnEditFocusLost", setWant)
    r.del:SetScript("OnClick", function() if r.id then S.Remove(r.id) end end)
    r.del:SetScript("OnEnter", function(self) tip(self, { "Remove from your list" }) end)
  end
  r.del:SetScript("OnLeave", hideTip)
  return r
end

local function build()
  if f then return f end
  f = CreateFrame("Frame", "KinaShopping", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, 110); f:SetPoint("CENTER", 320, 40)
  f:SetFrameStrata("HIGH"); f:SetToplevel(false); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true)



  local function startMove(self)
    C.dragging = self
    if self.docked then self.moved = true end
    self:StartMoving()
  end
  S.StartMove = startMove
  local function stopMove(self)
    self:StopMovingOrSizing(); C.dragging = nil
    if self.docked then self.moved = true; return end
    if C.SavePos then C.SavePos(self, "shop") end
  end
  S.StopMove = stopMove
  if C.RestorePos then C.RestorePos(f, "shop", "CENTER", UIParent, "CENTER", 320, 40) end
  if C.Skin and C.Skin.On and C.Skin.On() and C.Skin.Frame then
    C.Skin.Frame(f, 20)
    if C.IronGrab then C.IronGrab(f, function() startMove(f) end, function() stopMove(f) end, { outset = 14, grip = 0 }) end
  elseif f.SetBackdrop then
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", startMove); f:SetScript("OnDragStop", stopMove)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.97); f:SetBackdropBorderColor(0.86, 0.6, 0.2, 1)
  end
  local title = text(f, "GameFontNormal"); title:SetPoint("TOPLEFT", 14, -9)
  if C.Cos and C.Cos.Font then C.Cos.Font(title, 14, "") end
  title:SetText(GOLD .. "Shopping list|r"); title:SetTextColor(1, 0.78, 0.34)
  f.sub = text(f, "GameFontDisableSmall"); f.sub:SetPoint("LEFT", title, "RIGHT", 10, 0)
  local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -2, -2); x:SetSize(24, 24)
    if C.Skin and C.Skin.CornerX then C.Skin.CornerX(f, x) end
  x:SetScript("OnClick", function() S.Roll(false) end)

  f.cols = {}
  for _, c in ipairs({ { "Item", 39, "LEFT" }, { "Have", 252, "RIGHT" }, { "Want", 292, "CENTER" }, { "To buy", 394, "RIGHT" } }) do
    local t = text(f, "GameFontDisableSmall"); t:SetText(c[1])
    if c[3] == "LEFT" then t:SetPoint("TOPLEFT", c[2], -31) elseif c[3] == "CENTER" then t:SetPoint("TOP", f, "TOPLEFT", c[2], -31)
    else t:SetPoint("TOPRIGHT", f, "TOPLEFT", c[2], -31) end
    f.cols[#f.cols + 1] = t
  end
  f.empty = text(f, "GameFontDisableSmall"); f.empty:SetWidth(W - 40); f.empty:SetJustifyH("LEFT")
  if f.empty.SetWordWrap then f.empty:SetWordWrap(true) end
  f.empty:SetText("Nothing on your list yet. Right-click an item in Kina prices (/kp) for Add to shopping list, add one from your bags, or click + To craft on a recipe.")
  f.rows = {}
  for i = 1, MAX_ROWS do f.rows[i] = makeRow(i, false) end
  f.sum = text(f); f.sumR = text(f)

  f.secSug = CreateFrame("Button", nil, f); f.secSug:SetSize(W - 28, 16)
  f.secSug.mark = f.secSug:CreateTexture(nil, "ARTWORK"); f.secSug.mark:SetSize(13, 13); f.secSug.mark:SetPoint("LEFT", 2, 0)
  f.secSug.t = text(f.secSug, "GameFontNormalSmall"); f.secSug.t:SetPoint("LEFT", 20, 0)
  f.secSug:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
  f.secSug:SetScript("OnClick", function() S.sugOpen = not S.SugOpen(); S.Draw() end)
  f.secSug:SetScript("OnEnter", function(self) tip(self, { "From your bags", "Consumables you carry that aren't on the list. Set how many you want to keep and click + Add; the x stops suggesting it." }) end)
  f.secSug:SetScript("OnLeave", hideTip)
  f.sug = {}
  for i = 1, MAX_SUG do f.sug[i] = makeRow(i, true) end
  f.hint = text(f, "GameFontDisableSmall"); f.hint:SetWidth(W - 32); f.hint:SetJustifyH("LEFT")
  if f.hint.SetWordWrap then f.hint:SetWordWrap(true) end
  f.auto = CreateFrame("Button", nil, f); f.auto:SetSize(W - 28, 18); f.auto:Hide()
  f.auto.sw = f.auto:CreateTexture(nil, "ARTWORK"); f.auto.sw:SetSize(28, 14); f.auto.sw:SetPoint("LEFT", 2, 0)
  f.auto.t = text(f.auto); f.auto.t:SetPoint("LEFT", 38, 0); f.auto.t:SetText("Open this with my professions")
  f.auto:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
  f.auto:SetScript("OnClick", function() S.SetCraftAuto(not S.CraftAuto()); if C.PlayClick then C.PlayClick() end; S.Draw() end)
  f.auto:SetScript("OnEnter", function(self) tip(self, { "Open this with my professions", "On: the list opens beside your profession window whenever there's something on it. Off: it waits on its Shopping list button there." }) end)
  f.auto:SetScript("OnLeave", hideTip)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d)
    if C.CraftPlan and C.CraftPlan.Wheel(d) then return end
    S.offset = (S.offset or 0) - d * 3; S.Draw()
  end)
  f:SetScript("OnHide", function() if S.buy and S.buy.stage == "quoted" then S.ClearBuy(true) end; if S.Tab then S.Tab() end end)
  tinsert(UISpecialFrames, "KinaShopping")
  f:Hide()
  return f
end
S.Build = build
function S.Frame() return f end

local tab
local function tabShown() return tab and tab:IsShown() end
function S.SugOpen() if S.sugOpen ~= nil then return S.sugOpen end; return S.Count() == 0 end
local function place(w, y) w:ClearAllPoints(); w:SetPoint("TOPLEFT", 14, y) end
function S.Draw()
  if not (f and f:IsShown()) then return end
  f.sub:SetText(UnitName and UnitName("player") or "")
  local b = S.buy
  if b and b.stage == "buying" and now() - b.at > 8 then S.buy = nil; b = nil end
  local rows = S.Rows()
  local PL = C.CraftPlan
  local crafts = PL and PL.Count() or 0
  local show = crafts > 0 and PL.Open() and 6 or MAX_ROWS
  local off = math.max(0, math.min(S.offset or 0, math.max(0, #rows - show)))
  S.offset = off
  local y = -44
  for _, t in ipairs(f.cols) do if #rows > 0 then t:Show() else t:Hide() end end
  if #rows == 0 and crafts > 0 then f.empty:Hide(); y = -26
  elseif #rows == 0 then f.empty:ClearAllPoints(); f.empty:SetPoint("TOPLEFT", 18, -32); f.empty:Show(); y = -62 else f.empty:Hide() end
  local need, cost, unpriced = 0, 0, false
  for _, e in ipairs(rows) do
    if e.need > 0 then
      need = need + 1
      if e.price then cost = cost + e.price * e.need else unpriced = true end
    end
  end
  for i = 1, MAX_ROWS do
    local r, e = f.rows[i], i <= show and rows[i + off] or nil
    if e then
      place(r, y); y = y - ROW_H
      r.id = e.id
      r.icon:SetTexture(iconOf(e.id)); r.name:SetText(nameOf(e.id))
      r.have:SetText(WHITE .. e.have .. "|r" .. ((e.mail or 0) > 0 and (TEAL .. " +" .. e.mail .. "|r") or ""))
      if not (r.want.HasFocus and r.want:HasFocus()) then r.want:SetText(tostring(e.want)) end
      local mine = b and b.id == e.id
      if mine and b.stage == "quoted" then r.buyN:SetText((S.Jumped(b) and RED or AMBER) .. C.Money(b.total or 0) .. "|r")
      elseif e.need > 0 then r.buyN:SetText(AMBER .. e.need .. "|r")
      else r.buyN:SetText((e.mail or 0) > 0 and (TEAL .. e.mail .. " in mail|r") or "") end
      r.stocked = not (e.need > 0 or mine)
      if not r.stocked then
        r.act:SetText(mine and (b.stage == "quoted" and "Confirm" or b.stage == "buying" and "Buying" or "Asking") or "Buy")
        if C.ahOpen then r.act:Enable() else r.act:Disable() end
        stockedLook(r.act, false)
      else

        r.act:SetText(STOCKED .. "Stocked|r"); r.act:Enable()
        stockedLook(r.act, true)
      end
      r.act:Show()
      r:Show()
    else r.id = nil; r:Hide() end
  end
  y = y - 4
  if #rows > 0 then
    f.sum:ClearAllPoints(); f.sum:SetPoint("TOPLEFT", 16, y)
    f.sum:SetText(GREY .. (need == 0 and "all stocked" or (need .. " to restock")) .. (#rows > show and ("  ·  scroll for " .. (#rows - show) .. " more") or "") .. "|r")
    f.sumR:ClearAllPoints(); f.sumR:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, y)
    f.sumR:SetText(need > 0 and cost > 0 and ("About " .. C.Money(math.floor(cost + 0.5)) .. (unpriced and "+" or "") .. GREY .. " at today's prices|r") or "")
    f.sum:Show(); f.sumR:Show()
    if (f.sum:GetStringWidth() or 0) + (f.sumR:GetStringWidth() or 0) + 12 > W - 32 then y = y - 15; f.sumR:ClearAllPoints(); f.sumR:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, y) end
    y = y - 16
  else f.sum:Hide(); f.sumR:Hide() end
  if PL then
    local ok, to = pcall(PL.Draw, f, y)
    if ok then y = to elseif C.LogError then C.LogError("to craft", to) end
  end
  local sug = S.Suggestions()
  if #sug > 0 then
    local open = S.SugOpen()
    f.secSug:ClearAllPoints(); f.secSug:SetPoint("TOPLEFT", 14, y - 2); f.secSug:Show()
    f.secSug.mark:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    f.secSug.t:SetText(GOLD .. "From your bags|r  " .. GREY .. #sug .. (#sug == 1 and " item" or " items") .. " you could add|r")
    y = y - 20
    if not open then sug = {} end
  else f.secSug:Hide() end
  for i = 1, MAX_SUG do
    local r, e = f.sug[i], sug[i]
    if e then
      place(r, y); y = y - ROW_H
      r.id, r.haveN = e.id, e.have
      r.icon:SetTexture(iconOf(e.id)); r.name:SetText(e.name)
      r.have:SetText(GREY .. "have " .. e.have .. "|r")
      if not (r.want.HasFocus and r.want:HasFocus()) then r.want:SetText(tostring(math.max(1, e.have))) end
      r.buyN:SetText("")
      r:Show()
    else r.id = nil; r:Hide() end
  end

  if b and b.stage == "quoted" then
    local h = string.format("Buy %d %s for %s (%s each)? Click Confirm within %d seconds.", b.qty or 0, nameOf(b.id), C.Money(b.total or 0), C.Money(b.unit or 0), QUOTE_LIFE)
    if S.Jumped(b) then h = h .. " " .. RED .. "That's well above today's scan price.|r" end
    f.hint:ClearAllPoints(); f.hint:SetPoint("TOPLEFT", 16, y - 4); f.hint:SetText(WHITE .. h .. "|r"); f.hint:Show()
    y = y - 4 - math.max(12, f.hint:GetStringHeight() or 12)
  elseif b and (b.stage == "buying" or b.stage == "asking") then


    local h = b.stage == "buying" and string.format("Buying %d %s for %s: waiting for the auction house to hand them over (a few seconds).", b.qty or 0, nameOf(b.id), C.Money(b.total or 0))
      or ("Asking the auction house what " .. (b.qty or 0) .. " " .. nameOf(b.id) .. " cost right now.")
    f.hint:ClearAllPoints(); f.hint:SetPoint("TOPLEFT", 16, y - 4); f.hint:SetText("|cffffc54a" .. h .. "|r"); f.hint:Show()
    y = y - 4 - math.max(12, f.hint:GetStringHeight() or 12)
  else f.hint:SetText(""); f.hint:Hide() end

  local function fit()
    local tall = -y + 10
    if f:GetHeight() ~= tall then f:SetHeight(tall); return true end
  end
  local grew = fit()
  local ok, _, kind = pcall(host)
  if not ok and C.LogError then C.LogError("shopping list", _) end

  if ok and kind == "craft" then
    y = y - 6
    f.auto:ClearAllPoints(); f.auto:SetPoint("TOPLEFT", 14, y); f.auto:Show()
    f.auto.sw:SetTexture("Interface\\AddOns\\Kina\\Media\\Cos\\" .. (S.CraftAuto() and "switch_on" or "switch_off"))
    y = y - 18
  else f.auto:Hide() end
  if (fit() or grew) and f.docked and not f.moved then S.Dock(true) end
  if S.Tab then S.Tab() end
  if C.CheckTextSoon then C.CheckTextSoon() end
end

function S.Refresh()
  if f and f:IsShown() then S.Draw() elseif tabShown() then S.Tab() end
  if C.Prices and C.Prices.ShopChanged then pcall(C.Prices.ShopChanged) end
end








local TAB_H = 20

function S.Blockers(ah)
  local out = {}
  local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
  local function add(fr, pad)
    if fr == f or fr == tab or fr == ah or not C.OnScreen(fr) then return end




    if fr == _G.KinaAutoPanel or (fr.GetParent and fr:GetParent() == _G.KinaAutoPanel) then return end
    if not (fr.IsMouseEnabled and fr:IsMouseEnabled()) then return end
    local l, b, r, t = C.ScreenRect(fr)
    local w, h = r - l, t - b
    if w < 24 or h < 14 or w * h > sw * sh * 0.6 then return end
    out[#out + 1] = { l - pad, b - pad, r + pad, t + pad }
  end
  for _, fr in ipairs({ UIParent:GetChildren() }) do
    local ok = pcall(function()
      add(fr, fr.kinaFrame and 14 or 0)
      local name = fr.GetName and fr:GetName()
      if fr ~= f and type(name) == "string" and name:find("^Kina") and C.OnScreen(fr) then
        for _, k in ipairs({ fr:GetChildren() }) do add(k, 0) end
      end
    end)
    if not ok then end
  end
  return out
end







S.GROW_MAX = 120
S.GROW_GAP = 24
function S.Grown(ah, l, b, r, t)
  local gl, gb, gr, gt = l, b, r, t
  local function look(fr, depth)
    if fr == f or fr == tab or fr == _G.KinaAutoPanel then return end
    if not (fr.IsShown and fr:IsShown()) then return end
    local ok, cl, cb, cr, ct = pcall(C.ScreenRect, fr)
    if ok and cl and cr and cb and ct and (cr - cl) >= 10 and (ct - cb) >= 10 then
      local vert = math.min(ct, t) - math.max(cb, b) > 0
      local horiz = math.min(cr, r) - math.max(cl, l) > 0
      if vert and cr > gr and cr - r <= S.GROW_MAX and cl < r + S.GROW_GAP then gr = cr end
      if vert and cl < gl and l - cl <= S.GROW_MAX and cr > l - S.GROW_GAP then gl = cl end
      if horiz and ct > gt and ct - t <= S.GROW_MAX and cb < t + S.GROW_GAP then gt = ct end
      if horiz and cb < gb and b - cb <= S.GROW_MAX and ct > b - S.GROW_GAP then gb = cb end
    end
    if depth < 2 and fr.GetChildren then for _, k in ipairs({ fr:GetChildren() }) do look(k, depth + 1) end end
  end
  if ah and ah.GetChildren then for _, k in ipairs({ ah:GetChildren() }) do pcall(look, k, 1) end end


  if UIParent and UIParent.GetChildren then
    for _, k in ipairs({ UIParent:GetChildren() }) do
      pcall(function()
        if k == ah then return end
        local nm = k.GetName and k:GetName()
        if type(nm) == "string" and nm:find("^Kina") then return end
        local cl, cb, cr, ct = C.ScreenRect(k)
        if not cl or (cr - cl) > S.GROW_MAX or (ct - cb) > (t - b) then return end
        look(k, 2)
      end)
    end
  end
  return gl, gb, gr, gt
end
function S.Spot(ah, keep)
  local l, b, r, t = C.ScreenRect(ah)
  if not l then return end
  local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
  local s = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  local rim = f.kinaFrame and 14 or 0
  local w, h = (f:GetWidth() + 2 * rim) * s, (f:GetHeight() + 2 * rim) * s
  local gl, gb, gr, gt = S.Grown(ah, l, b, r, t)
  local spots = {
    { side = "left", gl - 4 - w, t + TAB_H - h },
    { side = "up", l, gt + TAB_H + 2 },
    { side = "right", gr + 6, t - h },
    { side = "down", l, gb - 36 - h },
  }
  local around = S.Blockers(ah)
  if keep then for i, p in ipairs(spots) do if p.side == keep then table.insert(spots, 1, table.remove(spots, i)); break end end end
  local best
  for _, p in ipairs(spots) do
    local x1, y1 = p[1], p[2]
    local x2, y2 = x1 + w, y1 + h
    local on = math.max(0, math.min(x2, sw) - math.max(x1, 0)) * math.max(0, math.min(y2, sh) - math.max(y1, 0))
    p.cost = (w * h - on) * 4
    if p.cost < 1 then p.cost = 0 end
    for _, k in ipairs(around) do
      p.cost = p.cost + math.max(0, math.min(x2, k[3]) - math.max(x1, k[1])) * math.max(0, math.min(y2, k[4]) - math.max(y1, k[2]))
    end
    if not best or p.cost < best.cost then best = p end
    if p.cost == 0 then break end


    if keep and p.side == keep and p.cost <= w * h * 0.1 then break end
  end
  best.x, best.y = best[1] + rim * s, best[2] + rim * s
  best.empty = best.cost == 0
  best.area = w * h
  best.l, best.b, best.r, best.t = l, b, r, t
  return best
end




local HANG = { left = { "TOPRIGHT", "TOPLEFT" }, up = { "BOTTOMLEFT", "TOPLEFT" }, right = { "TOPLEFT", "TOPRIGHT" }, down = { "TOPLEFT", "BOTTOMLEFT" } }
function S.Dock(keep)
  local a, kind = host()
  if not (f and a) then return end
  local p = S.Spot(a, keep and f.docked and f.side or nil)
  if not p then return end
  local s = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  local mine, its = HANG[p.side][1], HANG[p.side][2]
  local x = p.x + (mine:find("RIGHT") and f:GetWidth() * s or 0) - (its:find("RIGHT") and p.r or p.l)
  local y = p.y + (mine:find("TOP") and f:GetHeight() * s or 0) - (its:find("TOP") and p.t or p.b)
  f.docked, f.side, f.dockKind = a, p.side, kind
  f:ClearAllPoints(); f:SetPoint(mine, a, its, x / s, y / s)
  return p
end

function S.Tab()
  local a, kind = host()
  local PL = C.CraftPlan

  local want = a and kind == "craft" or a and C.settings and C.settings.shopAtAH ~= false and (S.Count() > 0 or (PL and PL.Count() > 0) or (f and f:IsShown()) or #S.Suggestions() > 0)


  if C.ahOpen and C.db then
    local nm = a and a.GetName and a:GetName()
    C.db.shopTab = { t = C.Now(), v = C.version, host = type(nm) == "string" and nm or (a and "unnamed" or "none"), kind = kind, want = want and true or false,
      atAH = C.settings and C.settings.shopAtAH, n = S.Count(), plan = PL and PL.Count() or 0, sug = #S.Suggestions(), list = f and f:IsShown() and true or false }
  end
  if not want then if tab then tab:Hide() end; return end
  if not tab then
    tab = CreateFrame("Button", "KinaShoppingTab", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    tab:SetFrameStrata("HIGH"); tab:SetClampedToScreen(true); tab:SetHeight(TAB_H)
    if tab.SetBackdrop then
      tab:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      tab:SetBackdropColor(0.13, 0.09, 0.055, 1); tab:SetBackdropBorderColor(0.72, 0.53, 0.18, 1)
    end
    tab.mark = tab:CreateTexture(nil, "ARTWORK"); tab.mark:SetSize(13, 13); tab.mark:SetPoint("LEFT", 5, 0)
    tab.t = text(tab, "GameFontNormalSmall"); tab.t:SetPoint("LEFT", 22, 0)
    tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    tab:SetScript("OnClick", function() S.Roll(not (f and f:IsShown())) end)
    tab:SetScript("OnEnter", function(self) tip(self, { "Shopping list", (f and f:IsShown()) and "Click to roll it back in." or "Click to roll your shopping list out." }) end)
    tab:SetScript("OnLeave", hideTip)


    local acc = 0
    C.GuardScript(tab, "OnUpdate", "Shop:749", function(_, el)
      acc = acc + (el or 0)
      if acc < 0.25 then return end
      acc = 0
      local w = host()
      if not w then S.CraftClosed(); tab:Hide(); return end
      if tab.on ~= w then S.Tab(); return end

      if PL and f and f:IsShown() and PL.NeedSig then
        tab.sigT = (tab.sigT or 0) + 1
        if tab.sigT >= 2 then tab.sigT = 0; PL.LookSoon() end
      end
      local l, b, r, t = C.ScreenRect(w)
      local main = C.ui and C.ui.frame
      local key = string.format("%d,%d,%d,%d,%s", l or 0, b or 0, r or 0, t or 0, tostring(main and main:IsShown() and true or false))
      if tab.key ~= key then tab.key = key; tab.moved = true; return end
      if tab.moved and not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then
        tab.moved = nil; S.Tab()
        if f and f:IsShown() and f.docked and not f.moved then S.Dock(true) end
      end
    end)
  end
  local need = 0
  for _, e in ipairs(S.Rows()) do if e.need > 0 then need = need + 1 end end
  if PL then need = need + PL.ToBuy() end
  tab.t:SetText(GOLD .. "Shopping list|r  " .. (need > 0 and (AMBER .. need .. "|r") or (S.Count() + (PL and PL.Count() or 0) > 0 and (STOCKED .. "stocked|r") or "")))
  tab.mark:SetTexture(f and f:IsShown() and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
  tab:SetWidth(math.ceil((tab.t:GetStringWidth() or 90) + 30))
  tab:ClearAllPoints()
  tab.on = a
  local _, _, _, t = C.ScreenRect(a)
  if (t or 0) + TAB_H <= (UIParent:GetHeight() or 0) then tab:SetPoint("BOTTOMLEFT", a, "TOPLEFT", 6, -1)
  elseif kind == "craft" and not (C.CraftPrices.Clear and C.CraftPrices.Clear(a, 6, -1, tab:GetWidth(), TAB_H)) then
    tab:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 6, 1)
  else tab:SetPoint("TOPLEFT", a, "TOPLEFT", 6, -1) end
  tab:Show()

  local RANKS = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
  local okS, st = pcall(a.GetFrameStrata, a)
  tab:SetFrameStrata(okS and st and (RANKS[st] or 0) > RANKS.HIGH and st or "HIGH")
  local okL, lv = pcall(a.GetFrameLevel, a)
  if okS and okL and lv and st == tab:GetFrameStrata() then tab:SetFrameLevel(math.min(9000, lv + 50)) end
  if C.ahOpen and C.db and C.db.shopTab then C.db.shopTab.strata, C.db.shopTab.level, C.db.shopTab.shown = tab:GetFrameStrata(), tab:GetFrameLevel(), tab:IsShown() and true or false end
  return tab
end

function S.Roll(out)
  build()
  f.autoOpened = nil
  if out then S.Open() else f:Hide() end
  if C.ahOpen and ahFrame() and C.settings then C.settings.shopRolled = (not out) or nil end
  S.Tab()
end
function S.Open()
  build()
  if host() then f.moved = nil; f:Show(); if C.FrontKina then C.FrontKina(f) end; S.Draw(); S.Dock(); S.Tab(); return end
  if f.docked then
    f.docked, f.dockKind = nil, nil
    f:ClearAllPoints(); f:SetPoint("CENTER", 320, 40)
    if C.RestorePos then C.RestorePos(f, "shop", "CENTER", UIParent, "CENTER", 320, 40) end
  end
  f:Show(); S.Draw()
  if C.RaiseKina then C.RaiseKina(f) end
end
function S.Toggle() S.Roll(not (f and f:IsShown())) end

function S.Focus(id)
  if not (f and f:IsShown()) then return end
  for _, r in ipairs(f.rows) do
    if r.id == id and r:IsShown() then r.want:SetFocus(); if r.want.HighlightText then r.want:HighlightText() end; return true end
  end
end

function S.AddFromPrices(id)
  local added = S.Add(id)
  if added then C.Print("shopping list: added " .. nameOf(id) .. ". Type how many you want to carry.")
  else C.Print("shopping list: " .. nameOf(id) .. " is already on it.") end
  S.Open(); S.Focus(id)
end





function S.CraftAuto() return not (C.settings and C.settings.shopAtCraft == false) end
function S.SetCraftAuto(on) if C.settings then if on then C.settings.shopAtCraft = nil else C.settings.shopAtCraft = false end end end
local visit, again
function S.CraftOpened()
  local w, kind = host()
  if kind ~= "craft" then return false end
  if visit then S.Tab(); return true end
  visit = true
  build()
  local back = again and now() - again < 2
  again = nil
  local something = S.Count() > 0 or (C.CraftPlan and C.CraftPlan.Count() > 0)
  if not f:IsShown() and (back or S.CraftAuto() and something) then
    f.autoOpened, f.moved = true, nil
    f:Show(); S.Draw()
    local p = S.Dock()
    if p and not back and p.cost > 0.35 * p.area then f.autoOpened = nil; f:Hide() end
  elseif f:IsShown() then S.Draw() end
  S.Tab()
  return true
end
function S.CraftClosed()
  if not visit or craftFrame() then return end
  visit = nil
  if f and f:IsShown() and f.dockKind == "craft" and f.docked then again = now(); f.autoOpened = nil; f:Hide() end
  if f and f:IsShown() then S.Draw() end
  S.Tab()
end


local looking
local function lookSoon(tries)
  if S.CraftOpened() then looking = nil; return end
  local CP = C.CraftPrices
  if tries <= 0 then
    if not (CP and CP.ProfOpen and CP.ProfOpen()) or (looking or 0) >= 120 then looking = nil; return end
    looking = (looking or 0) + 1
    C.After(1, function() lookSoon(0) end)
    return
  end
  C.After(0.15, function() lookSoon(tries - 1) end)
end
S.LookSoon = lookSoon
for _, e in ipairs({ "TRADE_SKILL_SHOW", "CRAFT_SHOW" }) do C.On(e, function() looking = nil; C.After(0.05, function() lookSoon(8) end) end) end
for _, e in ipairs({ "TRADE_SKILL_CLOSE", "CRAFT_CLOSE" }) do C.On(e, function() C.After(0.05, S.CraftClosed) end) end

C.On("AUCTION_HOUSE_SHOW", function()
  if C.settings and C.settings.shopAtAH == false then return end
  C.After(0.3, function()
    if not C.ahOpen then return end
    if S.Count() == 0 and #S.Suggestions() == 0 and not (C.CraftPlan and C.CraftPlan.Count() > 0) then return end
    build()
    if not f:IsShown() and not C.settings.shopRolled then
      f.autoOpened, f.moved = true, nil
      f:Show(); S.Draw()
      local p = S.Dock()
      if p and not p.empty then f.autoOpened = nil; f:Hide() end
    elseif f:IsShown() then S.Dock(); S.Draw() end
    S.Tab()
  end)
end)
C.On("AUCTION_HOUSE_CLOSED", function()
  pendingFill = nil
  if S.buy then S.ClearBuy(S.buy.stage == "quoted") end
  if tab then tab:Hide() end
  if f and (f.autoOpened or f.docked) and f.dockKind ~= "craft" then f.autoOpened = nil; f:Hide() end
  if f and f:IsShown() then S.Draw() end
  C.After(0.1, function() if not C.ahOpen then S.Tab() end end)
end)
C.On("BAG_UPDATE_DELAYED", function() if f and f:IsShown() then S.Draw() elseif tabShown() then S.Tab() end end)
C.On("BAG_UPDATE", function()
  if not (f and f:IsShown()) or S.bagSoon then return end
  S.bagSoon = true
  C.After(0.4, function() S.bagSoon = nil; if f and f:IsShown() then S.Draw() end end)
end)
